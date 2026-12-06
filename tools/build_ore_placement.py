#!/usr/bin/env python3
"""Build Requiem's additive, manually editable native ore placement addon.

Authored coordinates are source data. Source masters/resources are read-only.
The addon copies unchanged winning interior CELL headers, writes only new local
FRMR references, and declares the sources of the cells and selected containers.
It never exports runtime instance IDs, deletes a reference, or copies an old
reference. Numeric mining yield/exhaustion remain in balance_config.lua.
"""
import argparse
from collections import Counter, defaultdict
import csv
from dataclasses import dataclass
import hashlib
import json
import math
from pathlib import Path
import re
import struct
import subprocess

from build_property_catalog import config_files, extract, records, subs, text

ROOT = Path(__file__).resolve().parents[1]
ADDON = 'Requiem_OrePlacement.omwaddon'
COAL = 'requiem_coal_vein'
COAL_MODEL = 'i\\Contain_rock_Apy_09.NIF'
MATERIALS = {'Медь': 'copperOre', 'Железо': 'ironOre', 'Уголь': 'coal', 'Серебро': 'silverOre',
             'Золото': 'goldOre', 'Орихалк': 'orichalcumOre', 'Стекло': 'rawGlass', 'Эбонит': 'rawEbony'}
GUARDED_MATERIALS = {'goldOre', 'orichalcumOre', 'rawGlass', 'rawEbony'}
CELL_HEADER_TAGS = {'NAME', 'DATA', 'INTV', 'WHGT', 'AMBI', 'RGNN', 'NAM5'}
REFERENCE_TAGS = {'FRMR', 'NAME', 'XSCL', 'ANAM', 'CNAM', 'INDX', 'DATA'}
ID_PATTERN = re.compile(r'^[a-z0-9][a-z0-9_.-]{0,95}$')


def sub(tag, value):
    return tag.encode('ascii') + struct.pack('<I', len(value)) + value


def record(kind, fields):
    payload = b''.join(sub(tag, value) for tag, value in fields)
    return struct.pack('<4sIII', kind.encode('ascii'), len(payload), 0, 0) + payload


def cstring(value, encoding='ascii'):
    if not isinstance(value, str) or not value or '\0' in value or any(ord(c) < 32 for c in value):
        raise ValueError('Invalid TES3 string')
    return value.encode(encoding) + b'\0'


def number(value, label, low, high):
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value) or not low <= value <= high:
        raise ValueError(f'{label}: expected finite number in [{low}, {high}]')
    return float(value)


def vector(value, label, low, high):
    if not isinstance(value, list) or len(value) != 3:
        raise ValueError(f'{label}: expected three coordinates')
    return [number(v, label, low, high) for v in value]


@dataclass(frozen=True)
class Plan:
    dungeon: str
    material: str
    count: int
    cells: frozenset
    placement_cells: frozenset = frozenset()


def read_plan(path, expected_dungeons=None, expected_veins=None):
    plans = {}
    with Path(path).open(encoding='utf-8-sig', newline='') as stream:
        for row in csv.DictReader(stream):
            dungeon = row['Подземелье']
            if not dungeon or dungeon in plans:
                raise ValueError('Duplicate/missing dungeon in approved plan')
            material = MATERIALS.get(row['Основная руда'])
            if material is None:
                raise ValueError(f'Unsupported proposed material: {dungeon}')
            count = int(row['Всего жил'])
            if count < 1:
                raise ValueError('Nonpositive planned count')
            cells = frozenset(c.strip().lower() for c in row['Части подземелья'].split(';') if c.strip())
            if not cells or not row['Код локации'].lower() in cells:
                raise ValueError(f'Missing primary cell in group: {dungeon}')
            specified = frozenset(c.strip().lower() for c in row['Размещение'].split(';') if c.strip())
            placement_cells = specified if specified <= cells else cells
            if material in GUARDED_MATERIALS and (not specified or not specified <= cells):
                raise ValueError(f'Guarded material needs exact allowed placement cells in plan: {dungeon}')
            plans[dungeon] = Plan(dungeon, material, count, cells, placement_cells)
    if (expected_dungeons is not None and len(plans) != expected_dungeons) or (expected_veins is not None and sum(p.count for p in plans.values()) != expected_veins):
        raise ValueError('Approved plan count changed; review expected dungeon/vein totals explicitly')
    cell_groups = [cell for plan in plans.values() for cell in plan.cells]
    if len(set(cell_groups)) != len(cell_groups):
        raise ValueError('A cell belongs to multiple planned dungeons')
    return plans


def mining_metadata(root):
    metadata = json.loads((root / 'tools/mining_sources.json').read_text())
    rows = {row['id']: row for row in metadata['veins']}
    if len(rows) != len(metadata['veins']):
        raise ValueError('Duplicate source mining record')
    rows[COAL] = {'id': COAL, 'material': 'coal', 'source': 'Requiem.omwaddon', 'model': COAL_MODEL}
    source = (root / 'scripts/Requiem/mining_catalog.lua').read_text()
    catalog = dict(re.findall(r"\['([^']+)'\]\s*=\s*'([^']+)'", source.split('veins=', 1)[1]))
    if catalog != {rid: row['material'] for rid, row in rows.items()}:
        raise ValueError('Mining catalog and verified native source metadata differ')
    return rows, metadata['materials']


@dataclass
class Sources:
    paths: list
    encoding: str
    objects: dict
    cells: dict
    refs: dict
    headers: dict
    definitions: dict
    owners: dict
    hashes: dict
    owned_refs: dict


def read_sources(paths, encoding, owned_refs=None):
    paths = [p for p in paths if p.name.lower() != ADDON.lower()]
    if len({p.name.lower() for p in paths}) != len(paths):
        raise ValueError('Duplicate source filename')
    if any('simplymining' in p.name.lower() for p in paths):
        raise ValueError('SimplyMining is incompatible with Requiem mining; use an independent source profile')
    objects, cells, refs, manifest = extract(paths, encoding)
    headers, definitions, owners = {}, {}, {}
    for path in paths:
        for kind, fields, flags in records(path):
            values = dict(fields)
            if kind in {'CONT', 'INGR', 'NPC_', 'CREA', 'FACT'}:
                rid = text(values['NAME'], encoding).lower()
                if 'DELE' in values or flags & 0x20:
                    definitions.pop(rid, None)
                    owners.pop(rid, None)
                else:
                    source = path.name
                    prior = definitions.get(rid)
                    if (kind == 'CONT' and re.fullmatch(r't_cyr_mine_orechcopp0[1-7]', rid)
                            and source == 'Requiem_RU.omwaddon' and prior and prior[2] == 'Tamriel_Data.esm'
                            and len(fields) == len(values) and dict(prior[1], FNAM=values.get('FNAM')) == values):
                        source = prior[2]
                    definitions[rid] = (kind, values, source)
                    if kind in {'NPC_', 'FACT'}:
                        owners[rid] = (kind, path.name)
            if kind == 'CELL':
                split = next((i for i, (tag, _) in enumerate(fields) if tag in {'FRMR', 'MVRF'}), len(fields))
                prefix = fields[:split]
                values = dict(prefix)
                bits, _, _ = struct.unpack('<Iii', values['DATA'])
                if bits & 1:
                    cid = text(values['NAME'], encoding).lower()
                    if 'DELE' in values or flags & 0x20:
                        headers.pop(cid, None)
                    else:
                        # NAM0 is only a temp-reference layout marker, not a
                        # physical CELL property, and must not count old refs.
                        unknown = set(dict(prefix)) - CELL_HEADER_TAGS - {'NAM0'}
                        if unknown:
                            raise ValueError(f'Unsupported source CELL header: {cid}: {unknown}')
                        actual = [(t, v) for t, v in prefix if t != 'NAM0']
                        previous = headers.get(cid)
                        # The main addon may already contain our prior additive
                        # CELL. An identical header has no new provenance.
                        if not (path.name.startswith('Requiem') and previous and previous[0] == actual):
                            headers[cid] = (actual, path.name)
    hashes = {row['file']: row['sha256'] for row in manifest}
    return Sources(paths, encoding, objects, cells, refs, headers, definitions, owners, hashes, owned_refs or {})


def stable_ref_number(authored_id):
    """Local 24-bit native ref index; adding rows does not renumber old refs."""
    value = int.from_bytes(hashlib.blake2b(authored_id.encode('ascii'), digest_size=3,
                                         person=b'RQOreRef').digest(), 'little')
    return value or 1


def native_front(rotation):
    """Native TES3 local +Z under Rx(-x) Ry(-y) Rz(-z), not Lua compose order.

    Confirmed independently by loading authored and canonical one-node plugins
    in OpenMW and comparing the actual world-space basis and targetability.
    The selected exposed-face model pools all use local +Z as their front.
    """
    x, y, _ = rotation
    return [-math.sin(y), math.sin(x) * math.cos(y), math.cos(x) * math.cos(y)]


def validate_placements(document, plans, metadata, raw_materials, sources):
    if not isinstance(document, dict) or type(document.get('schemaVersion')) is not int or document.get('schemaVersion') != 1:
        raise ValueError('Expected authored placement schemaVersion=1')
    rows = document.get('placements')
    if not isinstance(rows, list):
        raise ValueError('Expected placements array')
    if ('placementCount' in document and document['placementCount'] != len(rows)) or ('dungeonCount' in document and document['dungeonCount'] != len(plans)):
        raise ValueError('Authored metadata counts differ from actual placements/approved plan')
    seen_ids, seen_native, seen_positions = set(), set(), set()
    counts = Counter()
    validated = []
    natural = set(metadata) | {f'rock_{material}_{i:02}' for material in ('ebony', 'glass', 'diamond') for i in range(1, 8)}
    all_plan_cells = {c for p in plans.values() for c in p.cells}
    for cell in all_plan_cells:
        if cell not in sources.cells or not sources.cells[cell]['interior'] or sources.cells[cell]['deleted']:
            raise ValueError(f'Missing/deleted/exterior approved cell: {cell}')
        if any(r['recordId'] in natural and r['refId'] not in sources.owned_refs for r in sources.refs.get(cell, [])):
            raise ValueError(f'Existing natural deposits in a planned dungeon: {cell}')
    for row in rows:
        if not isinstance(row, dict):
            raise ValueError('Placement must be an object')
        authored_id = row.get('id')
        if not isinstance(authored_id, str) or not ID_PATTERN.fullmatch(authored_id) or authored_id in seen_ids:
            raise ValueError('Invalid/duplicate authored placement id')
        seen_ids.add(authored_id)
        native_id = stable_ref_number(authored_id)
        if native_id in seen_native:
            raise ValueError('Native 24-bit reference hash collision; choose a different authored id')
        seen_native.add(native_id)
        if row.get('dungeon') not in plans:
            raise ValueError(f'Placement outside approved dungeon plan: {authored_id}')
        plan = plans[row['dungeon']]
        cid = row.get('cellId')
        if not isinstance(cid, str) or cid != cid.lower() or cid not in (plan.placement_cells or plan.cells):
            raise ValueError(f'Unapproved cell for dungeon: {authored_id}')
        if cid not in sources.headers or sources.headers[cid][1] != 'Morrowind.esm':
            raise ValueError(f'Approved CELL header is not an unchanged Morrowind interior: {cid}')
        rid = row.get('recordId')
        if rid not in metadata or metadata[rid]['material'] != plan.material:
            raise ValueError(f'Unknown/mismatched mining record: {authored_id}')
        definition = sources.definitions.get(rid)
        if not definition:
            raise ValueError(f'Unresolved placed container: {rid}')
        kind, fields, source = definition
        expected = metadata[rid]
        if expected['source'] == 'Bloodmoon.esm':
            raise ValueError(f'Bloodmoon-specific vein is not permitted in new Vvardenfell placements: {rid}')
        native_flags = struct.unpack('<I', fields.get('FLAG', b'\0' * 4))[0]
        if kind != 'CONT' or fields.get('SCRI') or not native_flags & 8 or not native_flags & 1:
            raise ValueError(f'Unsafe/scripted/non-organic mining container: {rid}')
        if text(fields.get('MODL', b''), sources.encoding).lower() != expected['model'].lower():
            raise ValueError(f'Source mining model changed: {rid}')
        if source != expected['source'] and not (rid == COAL and source in {'Requiem_RU.omwaddon', 'Requiem_EN.omwaddon'}):
            raise ValueError(f'Mining source overridden by unexpected plugin: {rid}: {source}')
        raw = sources.definitions.get(raw_materials[plan.material])
        if raw is None or raw[0] != 'INGR':
            raise ValueError(f'Unresolved raw mining payout: {plan.material}')
        position = vector(row.get('position'), f'{authored_id}.position', -1000000, 1000000)
        rotation = vector(row.get('rotation'), f'{authored_id}.rotation', -math.tau, math.tau)
        scale = number(row.get('scale'), f'{authored_id}.scale', 0.5, 2)
        # Native DATA stores float32. Detect duplicates after native rounding.
        packed = struct.pack('<3f', *position)
        if (cid, packed) in seen_positions:
            raise ValueError(f'Duplicate native placement position: {authored_id}')
        seen_positions.add((cid, packed))
        fields_out = [('FRMR', struct.pack('<I', native_id)), ('NAME', cstring(rid)),
                      ('XSCL', struct.pack('<f', scale))]
        required_sources = {expected['source'], sources.headers[cid][1]}
        for key, native_tag, kind in [('ownerNpcId', 'ANAM', 'NPC_'), ('ownerFactionId', 'CNAM', 'FACT')]:
            if row.get(key):
                owner = row[key]
                if not isinstance(owner, str) or owner != owner.lower() or sources.owners.get(owner, (None,))[0] != kind:
                    raise ValueError(f'Unknown ownership record: {authored_id}.{key}')
                fields_out.append((native_tag, cstring(owner, sources.encoding)))
                required_sources.add(sources.owners[owner][1])
        if 'factionRank' in row:
            rank = row['factionRank']
            if not row.get('ownerFactionId') or isinstance(rank, bool) or not isinstance(rank, int) or not -1 <= rank <= 9:
                raise ValueError(f'Invalid factionRank: {authored_id}')
            fields_out.append(('INDX', struct.pack('<i', rank)))
        fields_out.append(('DATA', struct.pack('<6f', *(position + rotation))))
        guard_distance = None
        evidence = row.get('evidence', {})
        if not isinstance(evidence, dict):
            raise ValueError('evidence must be an object')
        front_dot = None
        if evidence.get('normal') is not None:
            normal = vector(evidence['normal'], f'{authored_id}.evidence.normal', -1, 1)
            length = math.sqrt(sum(v * v for v in normal))
            if not 0.95 <= length <= 1.05:
                raise ValueError(f'Wall normal must be a unit vector: {authored_id}')
            front_dot = sum(a * b / length for a, b in zip(native_front(rotation), normal))
            if front_dot < 0.985:
                raise ValueError(f'Native TES3 Euler basis faces away from authored wall normal: {authored_id}')
        if plan.material in GUARDED_MATERIALS and not evidence.get('guardRefId'):
            raise ValueError(f'High-tier material needs an explicit fixed native guard: {authored_id}')
        if evidence.get('guardRefId'):
            guard = next((r for r in sources.refs.get(cid, []) if r['refId'] == evidence['guardRefId']), None)
            if guard is None or sources.objects.get(guard['recordId'], {}).get('type') not in {'NPC_', 'CREA'}:
                raise ValueError(f'Guard is not a native actor in the placement cell: {authored_id}')
            kind, guard_fields, _ = sources.definitions[guard['recordId']]
            ai = guard_fields.get('AIDT')
            fight = ai[2] if ai and len(ai) == 12 else (30 if kind == 'NPC_' else 90)
            npdt = guard_fields.get('NPDT', b'')
            health = (struct.unpack_from('<H', npdt, 38)[0] if kind == 'NPC_' and len(npdt) == 52 else
                      struct.unpack_from('<i', npdt, 40)[0] if kind == 'CREA' and len(npdt) == 96 else None)
            if plan.material in GUARDED_MATERIALS and (fight < 80 or health == 0):
                raise ValueError(f'High-tier guard is peaceful/low-aggression or a corpse: {authored_id}')
            guard_distance = math.dist(position, guard['position'][:3])
            if plan.material in GUARDED_MATERIALS and guard_distance > 1500:
                raise ValueError(f'High-tier deposit too far from its declared fixed guard: {authored_id}')
        counts[plan.dungeon] += 1
        validated.append(dict(row, nativeRefNumber=native_id, material=plan.material,
                              fields=fields_out, requiredSources=required_sources,
                              guardDistance=guard_distance, nativeFrontDotWall=front_dot))
    if counts != Counter({p.dungeon: p.count for p in plans.values()}):
        raise ValueError(f'Authored per-dungeon totals differ from approved plan: {dict(counts)}')
    return sorted(validated, key=lambda r: (r['cellId'], r['id']))


def build(document, plans, metadata, raw_materials, sources):
    rows = validate_placements(document, plans, metadata, raw_materials, sources)
    required = set().union(*(r['requiredSources'] for r in rows))
    if any(r['recordId'] == COAL for r in rows):
        required.add('Tribunal.esm')  # Requiem coal uses an original Tribunal mesh.
    allowed = {'Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm', 'Tamriel_Data.esm', 'Requiem.omwaddon'}
    if required - allowed:
        raise ValueError(f'Unexpected placement master dependencies: {required - allowed}')
    by_name = {p.name: p for p in sources.paths}
    if required - set(by_name):
        raise ValueError('Missing direct source master')
    masters = [p for p in sources.paths if p.name in required]
    cells = defaultdict(list)
    for row in rows:
        cells[row['cellId']].extend(row['fields'])
    header = [('HEDR', struct.pack('<fI32s256sI', 1.3, 0, b'Requiem',
                                 b'Authored additive ore veins; no runtime generation.', len(cells)))]
    for path in masters:
        header.extend([('MAST', cstring(path.name)), ('DATA', struct.pack('<Q', path.stat().st_size))])
    output = record('TES3', header)
    cell_header_hashes = {}
    for cid in sorted(cells):
        prefix = sources.headers[cid][0]
        output += record('CELL', prefix + cells[cid])
        cell_header_hashes[cid] = hashlib.sha256(b''.join(sub(t, v) for t, v in prefix)).hexdigest()
    report = {'schemaVersion': 1, 'addon': ADDON, 'sha256': hashlib.sha256(output).hexdigest(),
              'masters': [p.name for p in masters], 'dungeons': len(plans), 'veins': len(rows),
              'cells': len(cells), 'perDungeon': dict(sorted(Counter(r['dungeon'] for r in rows).items())),
              'perMaterial': dict(sorted(Counter(r['material'] for r in rows).items())),
              'sourceHashes': sources.hashes, 'unchangedCellHeaderHashes': cell_header_hashes,
              'references': [{k: r[k] for k in ('id', 'dungeon', 'cellId', 'recordId', 'nativeRefNumber', 'material', 'guardDistance', 'nativeFrontDotWall')} for r in rows],
              'status': 'NATIVE DATA VALIDATED; GAMEPLAY/ROUTES UNTESTED'}
    return output, report


def read_raw_records(path):
    """Keep the exact bytes of unrelated records, including header unknown bits."""
    with Path(path).open('rb') as stream:
        while header := stream.read(16):
            if len(header) != 16:
                raise ValueError('Truncated base record header')
            kind, size, unknown, flags = struct.unpack('<4sIII', header)
            payload = stream.read(size)
            if len(payload) != size:
                raise ValueError('Truncated base record')
            yield kind.decode('ascii'), list(subs(payload)), unknown, flags, header + payload


def read_owned_refs(path):
    if not path.exists():
        return {}
    document = json.loads(path.read_text())
    if document.get('schemaVersion') != 1 or document.get('addon') != 'Requiem.omwaddon':
        raise ValueError('Invalid previous placement ownership sidecar')
    result = {}
    for row in document['references']:
        ref = row['nativeRefNumber']
        if isinstance(ref, bool) or not isinstance(ref, int) or not 1 <= ref < 0x1000000 or ref != stable_ref_number(row['id']):
            raise ValueError('Invalid owned native placement index')
        identity = f'requiem.omwaddon:{ref:06x}'
        if identity in result:
            raise ValueError('Duplicate previous owned placement index')
        result[identity] = row
    return result


def split_reference_fields(fields):
    """A CELL header followed by complete FRMR/MVRF blocks, no reordering."""
    starts = [i for i, (tag, _) in enumerate(fields) if tag in {'FRMR', 'MVRF'}]
    if not starts:
        return fields, []
    blocks = [fields[start:end] for start, end in zip(starts, starts[1:] + [len(fields)])]
    return fields[:starts[0]], blocks


def build_merged(base, document, plans, metadata, raw_materials, sources, append_masters=False):
    """Add/update only sidecar-owned references inside the main addon.

    No self-master or localisation plugin placements. Existing master indices
    remain unchanged. Explicit append_masters adds missing source dependencies
    at the end of the existing list (the original main addon has no masters). An
    unexpected reference occupying a stable local index aborts the operation.
    Prior owned references must still match their explicit sidecar identity.
    """
    if base.name != 'Requiem.omwaddon':
        raise ValueError('Merge base must be the main Requiem.omwaddon')
    rows = validate_placements(document, plans, metadata, raw_materials, sources)
    records_in = list(read_raw_records(base))
    if not records_in or records_in[0][0] != 'TES3':
        raise ValueError('Missing main addon TES3 header')
    masters = [text(v, sources.encoding) for t, v in records_in[0][1] if t == 'MAST']
    required = set().union(*(r['requiredSources'] for r in rows)) - {'Requiem.omwaddon'}
    if any(r['recordId'] == COAL for r in rows):
        required.add('Tribunal.esm')
    missing = required - set(masters)
    if missing and not append_masters:
        raise ValueError(f'Main addon is missing required existing masters: {required - set(masters)}')
    added_masters = [p for p in sources.paths if p.name in missing]
    if missing - {p.name for p in added_masters}:
        raise ValueError('Missing appendable placement master')
    masters.extend(p.name for p in added_masters)
    owned = {int(rid.rsplit(':', 1)[1], 16): row for rid, row in sources.owned_refs.items()}
    wanted = {r['nativeRefNumber']: r for r in rows}
    seen_owned = set()
    touched_cells = set()
    new_fields = defaultdict(list)
    for row in rows:
        previous = owned.get(row['nativeRefNumber'])
        if not previous or previous['cellId'] != row['cellId']:
            new_fields[row['cellId']].extend(row['fields'])
    output_records = []
    preserved_records = []
    preserved_refs = []
    for kind, fields, unknown, flags, raw in records_in[1:]:
        if kind != 'CELL':
            output_records.append(raw)
            preserved_records.append(hashlib.sha256(raw).hexdigest())
            continue
        prefix, blocks = split_reference_fields(fields)
        values = dict(prefix)
        bits, x, y = struct.unpack('<Iii', values['DATA'])
        cid = text(values['NAME'], sources.encoding).lower() if bits & 1 else f'@exterior:{x},{y}'
        keep = []
        removed = False
        for block in blocks:
            ref_field = next((v for t, v in block if t == 'FRMR'), None)
            if ref_field is None:  # Preserve MVRF prefix blocks verbatim.
                keep.extend(block)
                continue
            index = struct.unpack('<I', ref_field)[0]
            if index in wanted and index not in owned:
                raise ValueError(f'Authored native index collides with an unrelated main reference: {index:06x}')
            if index in owned:
                old = owned[index]
                rid = text(dict(block)['NAME'], sources.encoding).lower()
                if old['cellId'] != cid or old['recordId'] != rid or block[0][0] != 'FRMR' or index in seen_owned:
                    raise ValueError('Previous owned placement changed outside its authored sidecar')
                seen_owned.add(index)
                replacement = wanted.get(index)
                if replacement and replacement['cellId'] == cid:
                    # Keep placements in their original order among unrelated references.
                    if [(t, v) for t, v in block if t != 'NAM0'] == replacement['fields']:
                        keep.extend(block)
                    else:
                        keep.extend(replacement['fields'])
                        keep.extend((t, v) for t, v in block if t == 'NAM0')
                        removed = True
                    continue
                removed = True
                # A temp-reference marker belongs to following references.
                keep.extend((t, v) for t, v in block if t == 'NAM0')
            else:
                keep.extend(block)
                preserved_refs.append(hashlib.sha256(b''.join(sub(t, v) for t, v in block)).hexdigest())
        additions = new_fields.pop(cid, [])
        if removed or additions:
            expected_prefix = sources.headers.get(cid, (None,))[0]
            if additions and [(t, v) for t, v in prefix if t != 'NAM0'] != expected_prefix:
                raise ValueError('Main CELL header differs from source physical properties')
            payload = b''.join(sub(t, v) for t, v in prefix + keep + additions)
            output_records.append(struct.pack('<4sIII', b'CELL', len(payload), unknown, flags) + payload)
            touched_cells.add(cid)
        else:
            output_records.append(raw)
            preserved_records.append(hashlib.sha256(raw).hexdigest())
    if seen_owned != set(owned):
        raise ValueError('Some previous sidecar-owned references disappeared from main addon')
    for cid, additions in sorted(new_fields.items()):
        output_records.append(record('CELL', sources.headers[cid][0] + additions))
        touched_cells.add(cid)
    kind, header_fields, unknown, flags, _ = records_in[0]
    updated_header = []
    for tag, value in header_fields:
        if tag == 'HEDR':
            if len(value) != 300:
                raise ValueError('Unexpected main HEDR layout')
            value = value[:296] + struct.pack('<I', len(output_records))
        updated_header.append((tag, value))
    if added_masters:
        # Native loader reads contiguous MAST/DATA immediately after HEDR.
        insertion = next(i for i, (t, _) in enumerate(updated_header) if t == 'HEDR') + 1
        while insertion < len(updated_header) and updated_header[insertion][0] in {'MAST', 'DATA'}:
            insertion += 1
        added_fields = []
        for path in added_masters:
            added_fields.extend([('MAST', cstring(path.name)), ('DATA', struct.pack('<Q', path.stat().st_size))])
        updated_header[insertion:insertion] = added_fields
    payload = b''.join(sub(t, v) for t, v in updated_header)
    output = struct.pack('<4sIII', b'TES3', len(payload), unknown, flags) + payload + b''.join(output_records)
    sidecar = {'schemaVersion': 1, 'addon': 'Requiem.omwaddon', 'references': [
        {k: r[k] for k in ('id', 'dungeon', 'cellId', 'recordId', 'nativeRefNumber', 'material')} for r in rows]}
    report = {'schemaVersion': 1, 'addon': 'Requiem.omwaddon', 'mode': 'merged-main',
              'sha256': hashlib.sha256(output).hexdigest(), 'masters': masters,
              'dungeons': len(plans), 'veins': len(rows), 'cells': len({r['cellId'] for r in rows}),
              'changedCells': len(touched_cells),
              'perDungeon': dict(sorted(Counter(r['dungeon'] for r in rows).items())),
              'perMaterial': dict(sorted(Counter(r['material'] for r in rows).items())),
              'sourceHashes': sources.hashes, 'references': sidecar['references'],
              'appendedMasters': [p.name for p in added_masters],
              'geometryChecks': [{k: r[k] for k in ('id', 'guardDistance', 'nativeFrontDotWall')} for r in rows],
              'preservedRecordHashes': preserved_records, 'preservedReferenceHashes': preserved_refs,
              'status': 'NATIVE DATA VALIDATED; GAMEPLAY/ROUTES UNTESTED'}
    return output, report, sidecar


def validate_merged_output(path, output, sources, report, native_tool=None):
    if path.read_bytes() != output:
        raise ValueError('Output differs from deterministic merged build')
    native = list(records(path))
    if struct.unpack_from('<I', dict(native[0][1])['HEDR'], 296)[0] != len(native) - 1:
        raise ValueError('Wrong merged HEDR record count')
    masters = [text(v, sources.encoding) for t, v in native[0][1] if t == 'MAST']
    if masters != report['masters'] or 'Requiem.omwaddon' in masters:
        raise ValueError('Main masters changed or self-master introduced')
    # Validate identity/field shape without replacing the source profile in
    # place: output can live in a verification checkout with the same basename.
    paths = [path if p.name == 'Requiem.omwaddon' else p for p in sources.paths]
    _, _, combined_refs, _ = extract(paths, sources.encoding)
    originals = {r['refId']: r for rows in sources.refs.values() for r in rows
                 if r['refId'] not in sources.owned_refs}
    combined = {r['refId']: r for rows in combined_refs.values() for r in rows}
    if any(combined.get(rid) != ref for rid, ref in originals.items()):
        raise ValueError('An unrelated native reference changed during merge')
    expected = {f"requiem.omwaddon:{r['nativeRefNumber']:06x}": r for r in report['references']}
    for identity, row in expected.items():
        native_ref = combined.get(identity)
        if not native_ref or native_ref['recordId'] != row['recordId'] or native_ref['cellId'] != row['cellId']:
            raise ValueError('Merged placement master index/record/cell mismatch')
    if len(set(combined) - set(originals)) != len(expected):
        raise ValueError('Merge introduced unexpected references')
    for source in sources.paths:
        if source.resolve() != path.resolve() and hashlib.sha256(source.read_bytes()).hexdigest() != sources.hashes[source.name]:
            raise ValueError('An independent source changed during merge')
    if native_tool:
        completed = subprocess.run([str(native_tool), '--encoding', 'win1251' if sources.encoding == 'cp1251' else 'win1252',
                                    '--loadcells', '--quiet', 'dump', str(path)], capture_output=True, text=True)
        if completed.returncode or 'error' in completed.stderr.lower():
            raise ValueError('OpenMW native loader failed: ' + completed.stderr + completed.stdout)
        report['nativeLoader'] = 'OpenMW esmtool --loadcells PASS'
    report['originalReferencePreservation'] = 'PASS'
    report['sourceHashPreservation'] = 'PASS'


def validate_output(path, output, sources, report, native_tool=None):
    """Inspect with native OpenMW loader and independent existing TES3 parser."""
    if path.read_bytes() != output:
        raise ValueError('Output bytes differ from deterministic build')
    parsed = list(records(path))
    if not parsed or parsed[0][0] != 'TES3' or any(k != 'CELL' for k, _, _ in parsed[1:]):
        raise ValueError('Placement addon contains unexpected record kinds')
    masters = [text(v, sources.encoding) for t, v in parsed[0][1] if t == 'MAST']
    if masters != report['masters']:
        raise ValueError('Unexpected native masters/order')
    if struct.unpack_from('<I', dict(parsed[0][1])['HEDR'], 296)[0] != len(parsed) - 1:
        raise ValueError('Wrong native HEDR record count')
    added = set()
    for kind, fields, flags in parsed[1:]:
        split = next(i for i, (t, _) in enumerate(fields) if t == 'FRMR')
        cid = text(fields[0][1], sources.encoding).lower()
        if flags or fields[:split] != sources.headers[cid][0]:
            raise ValueError('Original CELL properties changed')
        for tag, value in fields[split:]:
            if tag not in REFERENCE_TAGS:
                raise ValueError(f'Unexpected reference mutation: {tag}')
            if tag == 'FRMR':
                ref = struct.unpack('<I', value)[0]
                if not 1 <= ref < 0x1000000 or ref in added:
                    raise ValueError('Reference is not a distinct local additive FRMR')
                added.add(ref)
    if len(added) != report['veins']:
        raise ValueError('Wrong new reference total')
    _, _, original_refs, _ = extract(sources.paths, sources.encoding)
    _, _, combined_refs, _ = extract(sources.paths + [path], sources.encoding)
    originals = {r['refId']: r for rows in original_refs.values() for r in rows}
    combined = {r['refId']: r for rows in combined_refs.values() for r in rows}
    if any(combined.get(rid) != ref for rid, ref in originals.items()):
        raise ValueError('An original reference changed or disappeared')
    new = {rid: ref for rid, ref in combined.items() if rid not in originals}
    if len(new) != report['veins'] or any(not rid.startswith(ADDON.lower() + ':') for rid in new):
        raise ValueError('Native reference identity/master index error')
    for source in sources.paths:
        if hashlib.sha256(source.read_bytes()).hexdigest() != sources.hashes[source.name]:
            raise ValueError('Source master changed during generation')
    if native_tool:
        completed = subprocess.run([str(native_tool), '--encoding', 'win1251' if sources.encoding == 'cp1251' else 'win1252',
                                    '--loadcells', '--quiet', 'dump', str(path)], capture_output=True, text=True)
        if completed.returncode or 'Error' in completed.stderr or 'error' in completed.stderr:
            raise ValueError('OpenMW native esmtool failed: ' + completed.stderr + completed.stdout)
        report['nativeLoader'] = 'OpenMW esmtool --loadcells PASS'
    report['originalReferencePreservation'] = 'PASS'
    report['sourceHashPreservation'] = 'PASS'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--input', type=Path)
    parser.add_argument('--plan', type=Path)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--source', type=Path, action='append', help='Ordered native sources instead of config')
    parser.add_argument('--encoding', default='cp1251')
    parser.add_argument('--output', type=Path)
    parser.add_argument('--report', type=Path)
    parser.add_argument('--check', action='store_true', help='Compare output without writing')
    parser.add_argument('--native-tool', type=Path)
    parser.add_argument('--expect-dungeons', type=int)
    parser.add_argument('--expect-veins', type=int)
    parser.add_argument('--merge-main', action='store_true', help='Merge references into main addon only')
    parser.add_argument('--base', type=Path, help='Read this main addon as merge base; never mutate it unless also output')
    parser.add_argument('--owned-refs', type=Path, help='Explicit previous ownership sidecar; also updated after merge')
    parser.add_argument('--previous-owned-refs', type=Path, help='Read prior ownership here while writing the updated sidecar to --owned-refs')
    parser.add_argument('--append-masters', action='store_true', help='Append missing source masters without changing existing master indices')
    args = parser.parse_args()
    root = args.root.resolve()
    input_path = args.input or root / 'tools/ore_placements.json'
    plans = read_plan(args.plan or root / 'docs/DESIGN/ORE_PLACEMENT_PLAN.csv', args.expect_dungeons, args.expect_veins)
    paths, encoding = (args.source, args.encoding) if args.source else config_files(args.config)
    owned_path = args.owned_refs or root / 'tools/ore_placement_refs.json'
    base = args.base or root / 'Requiem.omwaddon'
    if args.merge_main:
        paths = [base if p.name == 'Requiem.omwaddon' else p for p in paths]
    prior_owned_path = args.previous_owned_refs or owned_path
    sources = read_sources(paths, encoding, read_owned_refs(prior_owned_path) if args.merge_main else None)
    metadata, raw_materials = mining_metadata(root)
    document = json.loads(input_path.read_text())
    if args.merge_main:
        output, report, sidecar = build_merged(base, document, plans, metadata, raw_materials, sources, args.append_masters)
    else:
        output, report = build(document, plans, metadata, raw_materials, sources)
    destination = args.output or root / ('Requiem.omwaddon' if args.merge_main else ADDON)
    if args.check:
        if not destination.exists() or destination.read_bytes() != output:
            raise ValueError('Missing/stale native placement addon')
    else:
        destination.write_bytes(output)
    if args.merge_main:
        validate_merged_output(destination, output, sources, report, args.native_tool)
        if not args.check:
            owned_path.write_text(json.dumps(sidecar, ensure_ascii=False, indent=2) + '\n')
    else:
        validate_output(destination, output, sources, report, args.native_tool)
    if args.report and not args.check:
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(f"Ore placement {'verified' if args.check else 'built'}: {report['dungeons']} dungeons, {report['veins']} veins, {report['cells']} cells")
    print('Masters: ' + ', '.join(report['masters']))
    if report.get('nativeLoader'):
        print(report['nativeLoader'])


if __name__ == '__main__':
    main()
