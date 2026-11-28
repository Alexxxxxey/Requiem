#!/usr/bin/env python3
"""Read-only export of the shared Lua enchantment-capacity owner.

The three official masters and explicitly crafted dependency gap fillers are
read-only inputs. Numeric policy remains in the real Requiem Lua owner/config.
No native records are created or modified: actual capacity is resolved in Lua.
"""
from __future__ import annotations

import argparse
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from armor_economy_values import MASTERS, OFFICIAL, deleted, lua_quote
from build_ingredient_harvest_patch import one, records
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
KINDS = {b'WEAP': 'weapon', b'ARMO': 'armor', b'CLOT': 'clothing'}
DATA = {b'WEAP': ('WPDT', 32, 20, '<H'), b'ARMO': ('AODT', 24, 16, '<i'),
        b'CLOT': ('CTDT', 12, 10, '<H')}


def native_type(record):
    tag, length, _, _ = DATA[record.kind]
    return struct.unpack_from('<H' if record.kind == b'WEAP' else '<i',
                              one(record.fields, tag, length),
                              8 if record.kind == b'WEAP' else 0)[0]


def capacity(record):
    tag, length, offset, fmt = DATA[record.kind]
    return struct.unpack_from(fmt, one(record.fields, tag, length), offset)[0] / 10


def excluded(record):
    """Explicit type policy, independent of capacity, names and physical weight."""
    if record.rid.startswith('bound_'):
        return True
    kind = native_type(record)
    return ((record.kind == b'WEAP' and kind in (11, 12, 13))
            or (record.kind == b'CLOT' and kind in (0, 2, 7)))


def validate_source(rid, record):
    if record.kind not in DATA or record.rid != rid or deleted(record):
        raise ValueError('Invalid/deleted capacity source: ' + rid)
    kind = native_type(record)
    legal = range({b'WEAP': 14, b'ARMO': 11, b'CLOT': 10}[record.kind])
    if kind not in legal or excluded(record):
        raise ValueError('Ineligible native capacity source/type: ' + rid)
    one(record.fields, 'NAME')
    for tag in ('FNAM', 'ENAM', 'SCRI'):
        if sum(t == tag for t, _ in record.fields) > 1:
            raise ValueError('Duplicate capacity source ' + tag + ': ' + rid)


def validate_values(values, sources):
    if not isinstance(values, dict) or set(values) != set(sources):
        raise ValueError('Capacity value/source scope mismatch')
    for rid, value in values.items():
        if (not isinstance(rid, str) or not rid or rid != rid.strip().lower()
                or not rid.isascii() or any(c in rid for c in '\t\r\n\0')):
            raise ValueError('Invalid capacity identity: ' + repr(rid))
        validate_source(rid, sources[rid])
        maximum = 2147483647 if sources[rid].kind == b'ARMO' else 65535
        if (isinstance(value, bool) or not isinstance(value, (int, float))
                or not value > 0 or not value * 10 <= maximum
                or value * 10 != int(value * 10)):
            raise ValueError('Capacity must be a positive native-tenths value: ' + rid)
    return values


def crafted_imports(root):
    """Read the existing exact support manifest and generated source metadata."""
    with tempfile.TemporaryDirectory(prefix='requiem-capacity-policy-') as raw:
        output, script = Path(raw) / 'imports.tsv', Path(raw) / 'imports.lua'
        script.write_text('''package.path=%s..'/?.lua;'..package.path
local manifest=require('scripts.Requiem.equipment_set_manifest').items
local catalog=require('scripts.Requiem.equipment_catalog').items
local out=assert(io.open(%s,'w'))
for id,row in pairs(manifest)do
 if row.supported==true and row.craftable==true then
  local source=assert(catalog[id], 'crafted item absent from catalog: '..id)
  if source.source=='OAAB_Data.esm'or source.source=='Tamriel_Data.esm'then
   assert(row.kind==source.kind,'crafted item kind mismatch: '..id)
   out:write(id,'\\t',row.kind,'\\t',source.source,'\\n')
  end
 end
end
out:close()
''' % (lua_quote(root), lua_quote(output)))
        library_runner()(script, True)
        imports = {}
        for line in output.read_text().splitlines():
            rid, kind, master = line.split('\t')
            if rid in imports or kind not in ('weapon', 'armor') or master not in MASTERS:
                raise ValueError('Invalid crafted capacity import policy: ' + rid)
            imports[rid] = (kind, master)
    return imports


def read_sources(paths, imports):
    by_name = {}
    for raw in paths:
        path = Path(raw)
        if path.name not in MASTERS:
            continue
        if path.name in by_name or not path.is_file():
            raise ValueError('Duplicate/missing capacity master: ' + str(path))
        by_name[path.name] = path
    if set(by_name) != set(MASTERS):
        raise ValueError('Missing capacity masters: ' + ', '.join(sorted(set(MASTERS) - set(by_name))))
    source, provenance, seen_imports = {}, {}, set()
    for name in MASTERS:
        seen = set()
        for record in records(by_name[name]):
            if record.kind not in DATA:
                continue
            rid = record.rid
            if name not in OFFICIAL and rid not in imports:
                continue
            if rid in seen:
                raise ValueError('Duplicate capacity source in ' + name + ': ' + rid)
            seen.add(rid)
            if name not in OFFICIAL:
                kind, master = imports[rid]
                if master != name or kind != KINDS[record.kind] or rid in source:
                    raise ValueError('Unexpected crafted capacity source/kind: ' + rid)
                seen_imports.add(rid)
            # Exclusions retain their native source capacity and never become
            # new overrides. Pauldrons deliberately receive material capacity;
            # their independent enchanting-recipient ban remains unchanged.
            if excluded(record):
                continue
            validate_source(rid, record)
            source[rid], provenance[rid] = record, name
    if seen_imports != set(imports):
        raise ValueError('Incomplete crafted capacity source census: '
                         + ', '.join(sorted(set(imports) - seen_imports)))
    return source, provenance, by_name


@dataclass
class EnchantmentCapacities:
    values: dict
    sources: dict
    provenance: dict
    metadata: dict
    paths: dict
    hashes: dict
    excluded: dict

    def verify_sources_unchanged(self):
        for path, expected in self.hashes.items():
            if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
                raise ValueError('Capacity master changed during generation: ' + str(path))


def read_capacities(root, paths):
    root = Path(root).resolve()
    paths = [Path(p) for p in paths]
    hashes = {p: hashlib.sha256(p.read_bytes()).hexdigest()
              for p in paths if p.name in MASTERS and p.is_file()}
    imports = crafted_imports(root)
    sources, provenance, source_paths = read_sources(paths, imports)
    with tempfile.TemporaryDirectory(prefix='requiem-capacity-values-') as raw:
        output, script = Path(raw) / 'values.tsv', Path(raw) / 'values.lua'
        native = '{' + ','.join('[%s]={type=%d,enchantCapacity=%.17g}'
                              % (lua_quote(rid), native_type(r), capacity(r))
                              for rid, r in sorted(sources.items())) + '}'
        kinds = '{' + ','.join('[%s]=%s' % (lua_quote(rid), lua_quote(KINDS[r.kind]))
                             for rid, r in sorted(sources.items())) + '}'
        script.write_text('''package.path=%s..'/?.lua;'..package.path
local owner=require('scripts.Requiem.equipment_enchantment_capacity')
local native=%s
local kinds=%s
local out=assert(io.open(%s,'w'))
local ids={};for id in pairs(native)do ids[#ids+1]=id end;table.sort(ids)
for _,id in ipairs(ids)do
 local value,meta=owner.resolve(id,kinds[id],native[id])
 meta=meta or{}
 if value~=nil then
  assert(type(value)=='number'and value>0,'invalid capacity value: '..id)
  out:write(id,'\\t',string.format('%%.17g',value),'\\t',meta.family or meta.material or meta.quality or'','\\t',meta.source or'','\\n')
 else
  assert(meta.excluded==true,'unclassified native capacity: '..id..' ('..tostring(meta.reason)..')')
  out:write(id,'\\tEXCLUDED\\t',meta.reason or'','\\t\\n')
 end
end
out:close()
''' % (lua_quote(root), native, kinds, lua_quote(output)))
        library_runner()(script, True)
        values, metadata, exclusions = {}, {}, {}
        for line in output.read_text().splitlines():
            rid, value, family, origin = line.split('\t')
            if value == 'EXCLUDED':
                exclusions[rid] = family
                continue
            number = float(value)
            values[rid] = int(number) if number.is_integer() else number
            metadata[rid] = {'family': family, 'source': origin}
    eligible = {rid: sources[rid] for rid in values}
    validate_values(values, eligible)
    result = EnchantmentCapacities(values, eligible,
                                  {rid: provenance[rid] for rid in values}, metadata,
                                  source_paths, hashes, exclusions)
    result.verify_sources_unchanged()
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--source', type=Path, action='append')
    parser.add_argument('--report', type=Path, required=True)
    args = parser.parse_args()
    from build_property_catalog import config_files
    values = read_capacities(args.root, args.source or config_files(args.config)[0])
    report = {'method': 'Shared Lua capacity owner executed offline; native records remain read-only.',
              'hashes': {str(k): v for k, v in values.hashes.items()},
              'count': len(values.values), 'excluded': values.excluded,
              'rows': [{'recordId': rid, 'kind': KINDS[values.sources[rid].kind],
                        'type': native_type(values.sources[rid]), 'capacity': value,
                        'originalCapacity': capacity(values.sources[rid]),
                        'sourceMaster': values.provenance[rid], **values.metadata[rid]}
                       for rid, value in values.values.items()]}
    args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n')
    print('PASS: %d native/logical capacities; source masters unchanged' % len(values.values))


if __name__ == '__main__':
    main()
