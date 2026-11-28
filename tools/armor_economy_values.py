#!/usr/bin/env python3
"""Resolve reviewed armor prices offline and patch only native AODT.value.

The runtime armor economy module remains the only numeric formula owner. This
adapter supplies real native armor types, authenticates three official masters
and eight deliberately crafted gap fillers, then executes that existing module.
English names for newly added overrides are authored Requiem translations.
External masters and their assets remain read-only.
"""
from __future__ import annotations
import argparse
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, one, records, sub
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
OFFICIAL = ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')
MASTERS = OFFICIAL + ('Tamriel_Data.esm', 'OAAB_Data.esm')
# Identity/type/source facts; numerical gameplay values belong in balance config.
CRAFT_IMPORTS = {
    'ab_a_dreughboots': ('OAAB_Data.esm', 5),
    'ab_a_dreughbracerl': ('OAAB_Data.esm', 9),
    'ab_a_dreughbracerr': ('OAAB_Data.esm', 10),
    'ab_a_dreughgreaves': ('OAAB_Data.esm', 4),
    'ab_a_dreughhelmclose': ('OAAB_Data.esm', 0),
    'ab_a_dreughpldleft': ('OAAB_Data.esm', 2),
    'ab_a_dreughpldright': ('OAAB_Data.esm', 3),
    't_de_ordinator_greaves_01': ('Tamriel_Data.esm', 4),
}
BOUND_IDS = {'bound_helm', 'bound_cuirass', 'bound_boots', 'bound_gauntlet_left',
             'bound_gauntlet_right', 'bound_shield'}


def deleted(record):
    return bool(record.flags & 0x20) or any(t == 'DELE' for t, _ in record.fields)


def armor_type(record):
    return struct.unpack_from('<i', one(record.fields, 'AODT', 24))[0]


def validate_values(values):
    if not isinstance(values, dict):
        raise ValueError('Expected exact armor price map')
    for rid, value in values.items():
        if (not isinstance(rid, str) or not rid or rid != rid.strip().lower()
                or not rid.isascii() or any(c in rid for c in '\t\r\n\0')):
            raise ValueError('Invalid armor price identity: ' + repr(rid))
        if type(value) is not int or not 0 <= value <= 2147483647:
            raise ValueError('Armor price must be an integer in 0..2147483647: ' + rid)
    if set(values) & BOUND_IDS:
        raise ValueError('System Bound Armor cannot be priced by the armor pass')
    return values


def validate_source(rid, record):
    if record.kind != b'ARMO' or record.rid != rid or deleted(record):
        raise ValueError('Invalid/deleted armor price source: ' + rid)
    if armor_type(record) not in range(11):
        raise ValueError('Invalid native armor type: ' + rid)
    one(record.fields, 'NAME')
    one(record.fields, 'FNAM')
    if sum(t == 'ENAM' for t, _ in record.fields) > 1:
        raise ValueError('Duplicate armor enchantment link: ' + rid)


def read_sources(paths):
    """Exact independent source allowlist, official winning order, eight imports."""
    by_name = {}
    for raw in paths:
        path = Path(raw)
        if path.name not in MASTERS:
            continue
        if path.name in by_name:
            raise ValueError('Duplicate armor source master: ' + path.name)
        if not path.is_file():
            raise ValueError('Missing armor source master: ' + str(path))
        by_name[path.name] = path
    if set(by_name) != set(MASTERS):
        raise ValueError('Missing armor source masters: ' + ', '.join(sorted(set(MASTERS) - set(by_name))))
    source, provenance, bound, seen_imports = {}, {}, set(), set()
    for name in MASTERS:
        seen = set()
        for record in records(by_name[name]):
            if record.kind != b'ARMO':
                continue
            rid = record.rid
            if name not in OFFICIAL and rid not in CRAFT_IMPORTS:
                continue
            if rid in seen:
                raise ValueError('Duplicate armor source identity in ' + name + ': ' + rid)
            seen.add(rid)
            if rid in BOUND_IDS:
                bound.add(rid)
                continue
            if name not in OFFICIAL:
                expected_file, expected_type = CRAFT_IMPORTS[rid]
                if expected_file != name or armor_type(record) != expected_type or rid in source:
                    raise ValueError('Unexpected crafted armor import source/type: ' + rid)
                seen_imports.add(rid)
            validate_source(rid, record)
            source[rid], provenance[rid] = record, name
    if bound != BOUND_IDS or seen_imports != set(CRAFT_IMPORTS):
        raise ValueError('Incomplete native Bound/approved crafted armor source census')
    return source, provenance, by_name


def lua_quote(value):
    # JSON's Unicode escapes are not Lua 5.1 escapes. All identifiers here are
    # ASCII; filesystem paths may contain Unicode and are written literally.
    return json.dumps(str(value), ensure_ascii=False)


@dataclass
class ArmorPrices:
    values: dict
    sources: dict
    provenance: dict
    metadata: dict
    paths: dict
    hashes: dict

    def verify_sources_unchanged(self):
        for path, expected in self.hashes.items():
            if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
                raise ValueError('Armor master changed during generation: ' + str(path))


def read_armor_prices(root, paths):
    root = Path(root).resolve()
    paths = [Path(path) for path in paths]
    # Freeze independent source bytes before parsing, not after: a master
    # changed during the source scan must also fail the final preflight.
    hashes = {p: hashlib.sha256(p.read_bytes()).hexdigest()
              for p in paths if p.name in MASTERS and p.is_file()}
    sources, provenance, source_paths = read_sources(paths)
    with tempfile.TemporaryDirectory(prefix='requiem-armor-values-') as raw_temp:
        temp = Path(raw_temp)
        output, script = temp / 'values.tsv', temp / 'values.lua'
        native = '{' + ','.join('[%s]={type=%d}' % (lua_quote(rid), armor_type(r))
                              for rid, r in sorted(sources.items())) + '}'
        imports = '{' + ','.join(lua_quote(rid) for rid in sorted(CRAFT_IMPORTS)) + '}'
        script.write_text('''package.path=%s..'/?.lua;'..package.path
local native=%s
local Armor={TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}}
function Armor.record(id)return native[id]end
package.loaded['openmw.types']={Armor=Armor}
local support=require('scripts.Requiem.equipment_set_manifest').items
for _,id in ipairs(%s)do
 local row=assert(support[id], 'missing crafted armor policy: '..id)
 assert(row.kind=='armor'and row.supported==true and row.craftable==true,'unapproved crafted armor policy: '..id)
end
local layer=require('scripts.Requiem.equipment_armor_economy_balance').items
local cfg=require('scripts.Requiem.balance_config').economy
for id in pairs(cfg.armorValues or{})do assert(native[id], 'exact armor price outside approved native cohort: '..id)end
local out=assert(io.open(%s,'w'))
local ids={};for id in pairs(native)do ids[#ids+1]=id end;table.sort(ids)
for _,id in ipairs(ids)do
 local row=assert(layer[id]or(id:sub(-2)=='_x'and layer[id:sub(1,-3)]),'missing logical armor economy: '..id)
 local v=assert(row.requiemValue,'missing logical armor value: '..id)
 assert(type(v)=='number'and v==math.floor(v)and v>=0 and v<=2147483647,'invalid final armor value: '..id)
 out:write(id,'\\t',string.format('%%.17g',v),'\\t',row.armorEconomyFamily or'','\\t',row.armorEconomySource or'','\\t',row.armorEconomyPriceSource or'','\\t',string.format('%%.17g',row.weight or 0),'\\n')
end
out:close()
''' % (lua_quote(root), native, imports, lua_quote(output)))
        library_runner()(script, True)
        values, metadata = {}, {}
        for line in output.read_text().splitlines():
            rid, value, family, origin, override, weight = line.split('\t')
            v = float(value)
            if not v.is_integer():
                raise ValueError('Nonintegral final armor price: ' + rid)
            values[rid] = int(v)
            metadata[rid] = dict(family=family, source=origin, exact=override == 'exact-item', weight=float(weight))
    validate_values(values)
    if set(values) != set(sources):
        raise ValueError('Final armor values differ from approved native cohort')
    result = ArmorPrices(values, sources, provenance, metadata, source_paths, hashes)
    result.verify_sources_unchanged()
    return result


def read_english_names(root=ROOT):
    names = json.loads((Path(root) / 'tools/armor_price_names.json').read_text())
    if not isinstance(names, dict) or any(not isinstance(k, str) or not isinstance(v, str)
                                         or not v or not v.isascii() or '\0' in v
                                         for k, v in names.items()):
        raise ValueError('Invalid authored English armor price names')
    return names


def patch_values(original_records, values, sources, *, english=False, names=None):
    """Price-only override; ENAM and every physical/script/flag byte retained."""
    validate_values(values)
    if set(values) != set(sources):
        raise ValueError('Armor value/source scope mismatch')
    names = {} if names is None else names
    for rid, source in sources.items():
        validate_source(rid, source)
    old = {}
    for r in original_records:
        if r.kind == b'ARMO' and r.rid in values:
            if r.rid in old:
                raise ValueError('Duplicate own armor price override: ' + r.rid)
            old[r.rid] = r
    replacements = {}
    for rid, value in values.items():
        r = old.get(rid, sources[rid])
        validate_source(rid, r)
        if armor_type(r) != armor_type(sources[rid]):
            raise ValueError('Own armor price type differs from source: ' + rid)
        translated = english and rid not in old
        if translated and (rid not in names or not names[rid] or not names[rid].isascii()):
            raise ValueError('Missing authored English armor price name: ' + rid)
        fields = []
        for tag, payload in r.fields:
            if tag == 'AODT':
                payload = payload[:8] + struct.pack('<i', value) + payload[12:]
            elif tag == 'FNAM' and translated:
                payload = names[rid].encode('ascii') + b'\0'
            fields.append(sub(tag, payload))
        replacements[rid] = Record(r.kind, b''.join(fields), r.unknown, r.flags)
    out = [replacements.get(r.rid, r) if r.kind == b'ARMO' else r for r in original_records]
    out.extend(replacements[rid] for rid in values if rid not in old)
    return out


def extend_price_masters(header):
    """Append dependencies without moving existing native CELL master indices."""
    fields = header.fields
    one(fields, 'HEDR', 300)
    masters = [v.rstrip(b'\0').decode('ascii') for t, v in fields if t == 'MAST']
    if len(masters) != len({name.lower() for name in masters}):
        raise ValueError('Duplicate native armor price master')
    index = next(n + 1 for n, (tag, _) in enumerate(fields) if tag == 'HEDR')
    blocks = 0
    while index < len(fields) and fields[index][0] == 'MAST':
        if index + 1 >= len(fields) or fields[index + 1][0] != 'DATA' or len(fields[index + 1][1]) != 8:
            raise ValueError('Malformed native armor master DATA block')
        index += 2
        blocks += 1
    if blocks != len(masters):
        raise ValueError('Native armor masters must form a contiguous block after HEDR')
    missing = [name for name in MASTERS if name.lower() not in {n.lower() for n in masters}]
    if not missing:
        return header
    extra = [(tag, value) for name in missing
             for tag, value in (('MAST', name.encode('ascii') + b'\0'), ('DATA', bytes(8)))]
    return Record(header.kind, b''.join(sub(t, v) for t, v in fields[:index] + extra + fields[index:]),
                  header.unknown, header.flags)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--source', type=Path, action='append', help='Explicit five independent masters')
    parser.add_argument('--report', type=Path, required=True)
    args = parser.parse_args()
    from build_property_catalog import config_files
    paths = args.source if args.source else config_files(args.config)[0]
    result = read_armor_prices(args.root, paths)
    report = {'method': 'Existing runtime armor economy executed offline with authentic native armor types; six system Bound identities excluded.',
              'hashes': {str(k): v for k, v in result.hashes.items()},
              'count': len(result.values),
              'rows': [{'recordId': rid, 'value': value, 'nativeValue': struct.unpack_from('<i', one(result.sources[rid].fields, 'AODT', 24), 8)[0],
                        'sourceMaster': result.provenance[rid], **result.metadata[rid]} for rid, value in result.values.items()]}
    args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n')
    print('PASS: %d exact offline armor values; source masters unchanged' % len(result.values))


if __name__ == '__main__':
    main()
