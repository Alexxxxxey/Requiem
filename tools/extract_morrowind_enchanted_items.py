#!/usr/bin/env python3
"""Offline base-game enchanted item evidence. Never edits ESM or runtime mechanics.

TES3 layouts: OpenMW components/esm3/load{ench,weap,armo,clot,book}.hpp,
effectlist.hpp. Reuses the project's strict subrecord reader.
"""
import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import json
import math
from pathlib import Path
import re
import struct
from build_property_catalog import subs

ITEM_TYPES = {'WEAP', 'ARMO', 'CLOT', 'BOOK'}
CLOTHING = ['pants', 'shoes', 'shirt', 'belt', 'robe', 'right_glove',
            'left_glove', 'skirt', 'ring', 'amulet']
CAST_TYPES = ['cast_once', 'on_strike', 'on_use', 'constant_effect']


def unpack(fmt, value, context):
    if len(value) != struct.calcsize(fmt):
        raise ValueError(f'{context}: expected {struct.calcsize(fmt)} bytes, got {len(value)}')
    result = struct.unpack(fmt, value)
    if any(isinstance(v, float) and not math.isfinite(v) for v in result):
        raise ValueError(context + ': non-finite number')
    return result


def read_records(path):
    with path.open('rb') as stream:
        while True:
            offset = stream.tell()
            header = stream.read(16)
            if not header:
                return
            if len(header) != 16:
                raise ValueError(f'Truncated record header at {offset}')
            kind, size, unknown, flags = struct.unpack('<4sIII', header)
            data = stream.read(size)
            if len(data) != size:
                raise ValueError(f'Truncated {kind!r} at {offset}')
            try:
                entries = list(subs(data))
            except (ValueError, UnicodeError) as error:
                raise ValueError(f'{kind!r} at {offset}: {error}') from error
            yield kind.decode('ascii'), entries, flags, offset, unknown


def raw(entries):
    return [{'tag': k, 'hex': v.hex()} for k, v in entries]


def decode(value, encoding):
    return value.split(b'\0', 1)[0].decode(encoding)


def lua(value):
    if value is None:
        return 'nil'
    if isinstance(value, bool):
        return 'true' if value else 'false'
    if isinstance(value, str):
        return '"' + ''.join('\\%03d' % ord(c) if ord(c) < 32 or ord(c) == 127
                             else '\\' + c if c in '\\"' else c for c in value) + '"'
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, list):
        return '{' + ','.join(lua(v) for v in value) + '}'
    return '{' + ','.join('[' + lua(k) + ']=' + lua(v) for k, v in sorted(value.items())) + '}'


def lua_document(data):
    # Each large entry has its own prototype: LuaJIT limits constants per function.
    lines = ['-- Generated read-only evidence; not loaded by gameplay.', 'local result = {}']
    for key, value in data.items():
        if isinstance(value, dict) and len(value) > 20:
            lines.append('result[' + lua(key) + '] = {}')
            for subkey, entry in value.items():
                lines.append('result[' + lua(key) + '][' + lua(subkey) + '] = (function() return ' + lua(entry) + ' end)()')
        else:
            lines.append('result[' + lua(key) + '] = (function() return ' + lua(value) + ' end)()')
    return '\n'.join(lines) + '\nreturn result\n'


def base_data(kind, fields):
    if kind == 'WEAP':
        v = unpack('<fIHHffH6BI', fields['WPDT'], 'WPDT')
        return dict(zip(['weight', 'value', 'type', 'health', 'speed', 'reach',
                         'enchantmentCapacityRaw', 'chopMin', 'chopMax', 'slashMin',
                         'slashMax', 'thrustMin', 'thrustMax', 'flags'], v))
    if kind == 'ARMO':
        v = unpack('<ifiiii', fields['AODT'], 'AODT')
        return dict(zip(['type', 'weight', 'value', 'health', 'enchantmentCapacityRaw', 'armor'], v))
    if kind == 'CLOT':
        v = unpack('<ifHH', fields['CTDT'], 'CTDT')
        return dict(zip(['type', 'weight', 'value', 'enchantmentCapacityRaw'], v))
    v = unpack('<fiiii', fields['BKDT'], 'BKDT')
    return dict(zip(['weight', 'value', 'isScroll', 'skill', 'enchantmentCapacityRaw'], v))


def extract(path, encoding='cp1251'):
    if path.name.lower() != 'morrowind.esm':
        raise ValueError('Only a file named Morrowind.esm is accepted; no load order or other masters')
    items, bases, enchantments, holders, lists, scripts = {}, {}, {}, {}, {}, {}
    refs, texts, duplicates = [], [], []
    seen = set()
    counts = Counter()
    source_enam = Counter()
    effect_definitions = {}
    header_count = None
    dialogue = ''
    for kind, entries, flags, offset, unknown in read_records(path):
        counts[kind] += 1
        fields = dict(entries)
        txt = lambda k: decode(fields.get(k, b''), encoding)
        rid = txt('NAME')
        if kind == 'TES3':
            if any(k == 'MAST' for k, _ in entries):
                raise ValueError('Base-game source unexpectedly has masters')
            _, _, _, _, header_count = unpack('<fI32s256sI', fields['HEDR'], 'HEDR')
        if kind in ITEM_TYPES | {'ENCH', 'NPC_', 'CREA', 'CONT', 'LEVI', 'SCPT'}:
            if kind == 'SCPT':
                rid = decode(fields['SCHD'][:32], encoding)
            key = (kind, rid.lower())
            if not rid:
                raise ValueError(f'{kind} without ID at {offset}')
            if key in seen:
                duplicates.append({'type': kind, 'id': rid, 'offset': offset})
            seen.add(key)
        if kind != 'CELL' and ('DELE' in fields or flags & 0x20):
            raise ValueError(f'Deleted source record {kind}/{rid} at {offset}: review required')
        if kind in ITEM_TYPES:
            data = base_data(kind, fields)
            data['enchantmentCapacity'] = data['enchantmentCapacityRaw'] / 10
            base = {'id': rid, 'recordType': kind, 'name': txt('FNAM'),
                    'model': txt('MODL'), 'icon': txt('ITEX'), 'scriptId': txt('SCRI'),
                    'recordFlags': flags, 'data': data, 'enchantmentId': txt('ENAM'),
                    'recordOffset': offset, 'headerUnknown': unknown,
                    'rawSubrecords': raw(entries)}
            bases[rid.lower()] = base
            if not base['enchantmentId']:
                continue
            source_enam[kind] += 1
            category = {'WEAP': 'weapon', 'ARMO': 'armor', 'BOOK': 'book', 'CLOT': 'clothing'}[kind]
            if kind == 'BOOK' and data['isScroll']:
                category = 'scroll'
            if kind == 'CLOT':
                if not 0 <= data['type'] < len(CLOTHING):
                    raise ValueError(f'Unknown CLOT type {rid}')
                category = CLOTHING[data['type']]
            items[rid.lower()] = {'id': rid, 'category': category, 'baseRecord': base}
        elif kind == 'ENCH':
            typ, cost, charge, bits = unpack('<4i', fields['ENDT'], 'ENDT/' + rid)
            if not 0 <= typ < len(CAST_TYPES):
                raise ValueError('Invalid enchantment type: ' + rid)
            effects = []
            for tag, value in entries:
                if tag == 'ENAM':
                    v = unpack('<Hbb5i', value, 'ENAM/' + rid)
                    effects.append(dict(zip(['effectId', 'skillId', 'attributeId', 'range',
                                             'area', 'duration', 'magnitudeMin', 'magnitudeMax'], v)))
            enchantments[rid.lower()] = {'id': rid, 'type': typ, 'castType': CAST_TYPES[typ],
                'cost': cost, 'charge': charge, 'flags': bits, 'autocalc': bool(bits & 1),
                'effects': effects, 'recordFlags': flags, 'recordOffset': offset,
                'headerUnknown': unknown, 'rawSubrecords': raw(entries)}
        elif kind == 'MGEF':
            effect_id, = unpack('<i', fields['INDX'], 'MGEF/INDX')
            effect_definitions[str(effect_id)] = {'id': effect_id, 'description': txt('DESC'),
                                                 'rawSubrecords': raw(entries)}
        elif kind in {'NPC_', 'CREA', 'CONT'}:
            inventory = []
            for tag, value in entries:
                if tag == 'NPCO':
                    n, name = unpack('<i32s', value, 'NPCO/' + rid)
                    inventory.append({'id': decode(name, encoding), 'count': n})
            holders[rid.lower()] = {'id': rid, 'recordType': kind, 'name': txt('FNAM'),
                                    'scriptId': txt('SCRI'), 'inventory': inventory}
        elif kind == 'LEVI':
            members = []
            for tag, value in entries:
                if tag == 'INAM':
                    members.append({'id': decode(value, encoding), 'level': None})
                elif tag == 'INTV':
                    if not members or members[-1]['level'] is not None:
                        raise ValueError('Unpaired LEVI INTV: ' + rid)
                    members[-1]['level'], = unpack('<H', value, 'LEVI/INTV')
            expected, = unpack('<I', fields['INDX'], 'LEVI/INDX')
            if expected != len(members) or any(m['level'] is None for m in members):
                raise ValueError('Invalid LEVI count/levels: ' + rid)
            lists[rid.lower()] = {'id': rid, 'entries': members,
                'flags': unpack('<I', fields['DATA'], 'LEVI/DATA')[0],
                'chanceNone': unpack('<B', fields['NNAM'], 'LEVI/NNAM')[0]}
        elif kind == 'CELL':
            split = next((i for i, (tag, _) in enumerate(entries) if tag in {'FRMR', 'MVRF'}), len(entries))
            head = dict(entries[:split])
            bits, x, y = unpack('<Iii', head['DATA'], 'CELL/DATA')
            cell = {'name': decode(head.get('NAME', b''), encoding), 'interior': bool(bits & 1),
                    'grid': [x, y], 'region': decode(head.get('RGNN', b''), encoding)}
            ref = None
            for tag, value in entries[split:]:
                if tag == 'MVRF':
                    raise ValueError('Moved reference unexpected in base master')
                if tag == 'FRMR':
                    ref = {'refId': unpack('<I', value, 'FRMR')[0], 'cell': cell, 'count': 1,
                           'rawSubrecords': []}
                    refs.append(ref)
                if ref is None:
                    continue
                ref['rawSubrecords'].append({'tag': tag, 'hex': value.hex()})
                if tag in {'NAME', 'ANAM', 'BNAM', 'CNAM', 'XSOL'}:
                    ref[{'NAME': 'id', 'ANAM': 'ownerNpc', 'BNAM': 'ownerGlobal',
                         'CNAM': 'ownerFaction', 'XSOL': 'soul'}[tag]] = decode(value, encoding)
                elif tag == 'DATA':
                    ref['positionRotation'] = list(unpack('<6f', value, 'CELL reference DATA'))
                elif tag in {'NAM9', 'INDX', 'INTV'}:
                    ref[{'NAM9': 'count', 'INDX': 'factionRank', 'INTV': 'remainingHealth'}[tag]] = unpack('<i', value, tag)[0]
                elif tag == 'XCHG':
                    ref['remainingCharge'] = unpack('<f', value, tag)[0]
                elif tag == 'DELE':
                    ref['deleted'] = True
        elif kind == 'SCPT':
            scripts[rid.lower()] = {'id': rid, 'source': txt('SCTX'), 'rawSubrecords': raw(entries)}
            texts.append({'recordType': kind, 'id': rid, 'field': 'SCTX', 'text': txt('SCTX')})
        elif kind == 'DIAL':
            dialogue = rid
        elif kind == 'INFO':
            for tag, value in entries:
                if tag in {'BNAM', 'SCVR'}:
                    texts.append({'recordType': kind, 'id': txt('INAM'), 'dialogue': dialogue,
                                  'field': tag, 'text': decode(value, encoding)})
    if counts['TES3'] != 1 or header_count != sum(counts.values()) - 1:
        raise ValueError('TES3 header record count mismatch')
    if duplicates:
        raise ValueError('Duplicate case-insensitive source IDs: ' + json.dumps(duplicates))
    missing = sorted({i['baseRecord']['enchantmentId'] for i in items.values()
                      if i['baseRecord']['enchantmentId'].lower() not in enchantments})
    if missing:
        raise ValueError('Missing ENCH links: ' + repr(missing))
    reference_ids = [r['refId'] for r in refs]
    if len(reference_ids) != len(set(reference_ids)):
        raise ValueError('Duplicate CELL reference numbers')
    refs_by_id = defaultdict(list)
    for ref in refs:
        if not ref.get('deleted'):
            refs_by_id[ref.get('id', '').lower()].append(ref)
    parents = defaultdict(list)
    for lid, entry in lists.items():
        for member in entry['entries']:
            parents[member['id'].lower()].append({'listId': lid, **member})
    inventories = defaultdict(list)
    for holder_id, holder in holders.items():
        for member in holder['inventory']:
            inventories[member['id'].lower()].append({'holderId': holder_id, **member})
    for key, item in sorted(items.items()):
        base = item['baseRecord']
        item['enchantment'] = enchantments[base['enchantmentId'].lower()]
        item['script'] = scripts.get(base['scriptId'].lower()) if base['scriptId'] else None
        if base['scriptId'] and item['script'] is None:
            raise ValueError('Missing script: ' + base['scriptId'])
        # TES3 has no template/base-item link. Matching assets are only candidates.
        item['unenchantedBaseCandidates'] = sorted(b['id'] for b in bases.values()
            if not b['enchantmentId'] and b['recordType'] == base['recordType']
            and b['model'].lower() == base['model'].lower() and base['model']
            and b['data'].get('type') == base['data'].get('type'))
        reachable, queue = set(), [key]
        list_links = []
        while queue:
            child = queue.pop()
            if child in reachable:
                continue
            reachable.add(child)
            for link in parents[child]:
                list_links.append({'childId': child, **link})
                queue.append(link['listId'])
        item['distribution'] = {
            'directReferences': refs_by_id[key],
            'leveledListLinks': list_links,
            'inventoryLinks': [dict(v, viaRecordId=r) for r in sorted(reachable) for v in inventories[r]],
            'leveledListWorldReferences': [r for lid in sorted(reachable - {key}) for r in refs_by_id[lid]],
            'textMentions': []}
    # Evidence only: mentions include conditions, removals and unreachable code, not guaranteed grants.
    token_re = re.compile(r'"([^"\r\n]*)"|([A-Za-z0-9_]+)')
    for context in texts:
        for number, line in enumerate(context['text'].splitlines(), 1):
            tokens = { (a or b).lower() for a, b in token_re.findall(line) }
            for key in sorted(tokens & items.keys()):
                items[key]['distribution']['textMentions'].append({
                    **{k: v for k, v in context.items() if k != 'text'}, 'line': number, 'text': line})
    used_holders = {v['holderId'] for i in items.values() for v in i['distribution']['inventoryLinks']}
    used_lists = {v['listId'] for i in items.values() for v in i['distribution']['leveledListLinks']}
    for hid in used_holders:
        holders[hid]['worldReferences'] = refs_by_id[hid]
    report = {'recordCounts': dict(sorted(counts.items())), 'headerRecordCount': header_count,
              'itemCount': len(items), 'equipmentCount': sum(i['category'] != 'scroll' for i in items.values()),
              'scrollCount': sum(i['category'] == 'scroll' for i in items.values()),
              'byRecordType': dict(sorted(source_enam.items())),
              'byCategory': dict(sorted(Counter(i['category'] for i in items.values()).items())),
              'enchantmentCount': len(enchantments),
              'usedEnchantmentCount': len({i['enchantment']['id'].lower() for i in items.values()}),
              'duplicateIds': duplicates, 'missingEnchantmentIds': missing, 'malformedRecords': [],
              'emptyEnchantments': sorted(e['id'] for e in enchantments.values() if not e['effects']),
              'unknownEffectIds': sorted({e['effectId'] for i in items.values() for e in i['enchantment']['effects']
                                         if str(e['effectId']) not in effect_definitions}),
              'sharedEnchantments': {eid: sorted(i['id'] for i in items.values() if i['enchantment']['id'].lower() == eid)
                  for eid, n in Counter(i['enchantment']['id'].lower() for i in items.values()).items() if n > 1}}
    return {'schemaVersion': 1, 'source': {'file': path.name, 'encoding': encoding,
            'sha256': hashlib.sha256(path.read_bytes()).hexdigest(), 'bytes': path.stat().st_size},
            'items': dict(sorted(items.items())), 'enchantments': dict(sorted(enchantments.items())),
            'effectDefinitions': effect_definitions,
            'distributionHolders': {k: holders[k] for k in sorted(used_holders)},
            'distributionLists': {k: lists[k] for k in sorted(used_lists)}, 'audit': report}


def manual_default(item):
    return {'reviewStatus': 'UNREVIEWED', 'classification': 'unknown',
            'artifact': 'unknown', 'questItem': 'unknown', 'specialUnique': 'unknown',
            'disenchantable': False, 'disenchantReason': 'script-sensitive' if item['baseRecord']['scriptId'] else 'pending-manual-review',
            'teachesArchetypes': [], 'baseItemId': '', 'balanceProfile': '',
            'balanceNotes': '', 'notes': ''}


def generate(source, output, reviews_path, encoding, index_path=None):
    catalog = extract(source, encoding)
    reviews = json.loads(reviews_path.read_text()) if reviews_path.exists() else {}
    for key, item in catalog['items'].items():
        review = reviews.setdefault(key, manual_default(item))
        if review.get('disenchantable') is True and (review.get('reviewStatus') != 'REVIEWED'
            or item['baseRecord']['scriptId'] or any(review.get(k) is not False for k in ('artifact', 'questItem', 'specialUnique'))):
            raise ValueError('Unsafe disenchant approval: ' + key)
        item['requiem'] = review
    catalog['audit']['orphanManualIds'] = sorted(set(reviews) - set(catalog['items']))
    if index_path is not None:
        index = {'source': catalog['source'], 'items': {k: {'recordType': i['baseRecord']['recordType'], 'category': i['category']} for k, i in catalog['items'].items()}}
        index_path.parent.mkdir(parents=True, exist_ok=True)
        index_path.write_text('-- Original Morrowind.esm IDs only; generated by the offline extractor.\nreturn ' + lua(index) + '\n')
    output.mkdir(parents=True, exist_ok=True)
    reviews_path.parent.mkdir(parents=True, exist_ok=True)
    reviews_path.write_text(json.dumps(reviews, ensure_ascii=False, indent=2, sort_keys=True) + '\n')
    (output / 'catalog.json').write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + '\n')
    (output / 'catalog.lua').write_text(lua_document(catalog))
    (output / 'audit.json').write_text(json.dumps(catalog['audit'], ensure_ascii=False, indent=2) + '\n')
    columns = ['id', 'category', 'name', 'recordType', 'enchantmentId', 'castType', 'charge', 'cost',
               'autocalc', 'scriptId', 'value', 'weight', 'effects', 'baseRecord',
               'unenchantedBaseCandidates', 'enchantment', 'script', 'distribution', 'requiem']
    for filename, scrolls in [('equipment.csv', False), ('scrolls.csv', True)]:
        with (output / filename).open('w', encoding='utf-8-sig', newline='') as stream:
            writer = csv.DictWriter(stream, fieldnames=columns)
            writer.writeheader()
            for item in catalog['items'].values():
                if (item['category'] == 'scroll') != scrolls:
                    continue
                base, ench = item['baseRecord'], item['enchantment']
                row = {**base['data'], **base, **ench, **item}
                row['id'] = item['id']
                writer.writerow({k: json.dumps(row[k], ensure_ascii=False, separators=(',', ':'))
                                 if isinstance(row.get(k), (dict, list)) else row.get(k) for k in columns})
    print(json.dumps({k: catalog['audit'][k] for k in ('itemCount', 'equipmentCount', 'scrollCount',
          'byRecordType', 'byCategory', 'emptyEnchantments', 'unknownEffectIds')}, ensure_ascii=False, indent=2))
    return catalog


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('--encoding', default='cp1251', choices=['cp1251', 'cp1252'])
    parser.add_argument('--output', type=Path, default=Path('docs/data/morrowind_enchanted_items'))
    parser.add_argument('--reviews', type=Path, default=Path('tools/morrowind_enchanted_item_reviews.json'))
    parser.add_argument('--index', type=Path, help='Optional offline ID index; no runtime collector is installed')
    args = parser.parse_args()
    generate(args.source, args.output, args.reviews, args.encoding, args.index)


if __name__ == '__main__':
    main()
