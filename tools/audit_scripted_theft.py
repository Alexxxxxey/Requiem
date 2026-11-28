#!/usr/bin/env python3
"""Read-only winning-content audit; classifications are candidates, not grants.

Reuse the property catalogue's load-order/reference parser. Never rewrite an
installed master, script, profile or addon. Runtime-spawned/current-save owners
are outside this static snapshot.
"""
import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import json
from pathlib import Path
import re
import struct

from build_property_catalog import config_files, extract, records, text

ITEM_TYPES = set('WEAP ARMO CLOT ALCH INGR MISC BOOK APPA LOCK PROB REPA LIGH'.split())
FEATURES = ('OnActivate', 'Activate', 'OnPCAdd', 'OnPCEquip', 'OnPCDrop',
            'Journal', 'AddTopic', 'AddItem', 'RemoveItem', 'StartScript',
            'Cast', 'MessageBox', 'Disable', 'Enable', 'GetDetected', 'SetPCCrimeLevel', 'ModPCCrimeLevel')
TABLE_FIELDS = {
    'items': ('record_id type name record_source script_id magic_scroll script_source script_sha256 '
              'features review_group world_references protected_world_references inventory_holders').split(),
    'scripts': 'script_id script_source script_sha256 item_records features review_group'.split(),
    'protected_references': ('record_id name script_id review_group ref_id cell_id npc_owner '
                             'faction_owner quest_permission').split(),
    'quest_permissions': 'record_id type name ref_id cell_id quest_permission npc_owner faction_owner'.split(),
}
TABLE_FIELDS['containers'] = TABLE_FIELDS['items']
TABLE_FIELDS['container_references'] = TABLE_FIELDS['protected_references']


def code_only(source):
    """Mask literals/comments, preserving token boundaries and newlines."""
    out = []
    for line in source.splitlines():
        quoted = False
        for char in line:
            if char == '"':
                quoted = not quoted
                out.append(' ')
            elif char == ';' and not quoted:
                break
            else:
                out.append(' ' if quoted else char)
        out.append('\n')
    return ''.join(out)


def classify(script_id, features, readable):
    if not readable:
        return 'source_unavailable'
    if script_id in {'nopickup', 'shrinegnisisrealmask'}:
        return 'not_a_pickup'
    if script_id.startswith('museum'):
        return 'museum_replacement_adapter_required'
    if 'OnActivate' in features or 'Activate' in features:
        return 'activation_adapter_required'
    return 'no_activation_candidate_untested'


def inspect(paths, encoding):
    before = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    items, scripts, inventories, containers = {}, {}, {}, {}
    for path in paths:
        for kind, entries, flags in records(path):
            fields = dict(entries)
            if kind == 'SCPT':
                rid = text(fields['SCHD'][:32], encoding).lower()
                if 'DELE' in fields or flags & 0x20:
                    scripts.pop(rid, None)
                    continue
                raw = fields.get('SCTX', b'').rstrip(b'\0')
                source = raw.decode(encoding)
                code = code_only(source)
                features = [f for f in FEATURES if re.search(r'\b' + f + r'\b', code, re.I)]
                scripts[rid] = dict(script_id=rid, script_source=path.name,
                    script_sha256=hashlib.sha256(raw).hexdigest(), features=features,
                    readable=bool(source.strip()))
            elif kind in ITEM_TYPES | {'NPC_', 'CREA', 'CONT'}:
                rid = text(fields.get('NAME', b''), encoding).lower()
                if 'DELE' in fields or flags & 0x20:
                    items.pop(rid, None)
                    inventories.pop(rid, None)
                    containers.pop(rid, None)
                    continue
                if kind in ITEM_TYPES:
                    book_data = fields.get('BKDT', b'')
                    magic_scroll = kind == 'BOOK' and len(book_data) >= 20 and bool(
                        struct.unpack_from('<i', book_data, 8)[0]) and bool(fields.get('ENAM', b'').rstrip(b'\0'))
                    items[rid] = dict(record_id=rid, type=kind,
                        name=text(fields.get('FNAM', b''), encoding), record_source=path.name,
                        script_id=text(fields.get('SCRI', b''), encoding).lower(), magic_scroll=magic_scroll)
                else:
                    inventories[rid] = [text(value[4:36], encoding).lower() for tag, value in entries
                                       if tag == 'NPCO' and struct.unpack_from('<i', value)[0] != 0]
                    if kind == 'CONT':
                        containers[rid] = dict(record_id=rid, type=kind,
                            name=text(fields.get('FNAM', b''), encoding), record_source=path.name,
                            script_id=text(fields.get('SCRI', b''), encoding).lower(), magic_scroll=False)
    objects, cells, groups, manifest = extract(paths, encoding)
    for entry in manifest:
        if entry['sha256'] != before[entry['file']]:
            raise RuntimeError('Content changed during audit; retry: ' + entry['file'])
    placed, holders = defaultdict(list), defaultdict(set)
    for group in groups.values():
        for ref in group:
            placed[ref['recordId']].append(ref)
    for holder, inventory in inventories.items():
        for rid in inventory:
            holders[rid].add(holder)
    rows, protected, script_counts = [], [], Counter()
    container_rows, container_refs = [], []
    for rid, item in sorted((items | containers).items()):
        if not item['script_id']:
            continue
        sid = item['script_id']
        script = scripts.get(sid, {})
        features = script.get('features', [])
        group = classify(sid, features, script.get('readable', False))
        hot = [ref for ref in placed[rid] if ref.get('ownerNpcId') or ref.get('ownerFactionId')]
        target_rows = container_rows if item['type'] == 'CONT' else rows
        target_refs = container_refs if item['type'] == 'CONT' else protected
        target_rows.append(dict(item, script_source=script.get('script_source', ''),
            script_sha256=script.get('script_sha256', ''), features='|'.join(features), review_group=group,
            world_references=len(placed[rid]), protected_world_references=len(hot),
            inventory_holders=len(holders[rid])))
        if item['type'] != 'CONT':
            script_counts[sid] += 1
        for ref in hot:
            target_refs.append(dict(record_id=rid, name=item['name'], script_id=sid,
                review_group=group, ref_id=ref['refId'], cell_id=ref['cellId'],
                npc_owner=ref.get('ownerNpcId', ''), faction_owner=ref.get('ownerFactionId', ''),
                quest_permission=ref.get('ownerGlobal', '')))
    script_rows = []
    for sid, number in sorted(script_counts.items()):
        script = scripts.get(sid, {})
        script_rows.append(dict(script_id=sid, script_source=script.get('script_source', ''),
            script_sha256=script.get('script_sha256', ''), item_records=number,
            features='|'.join(script.get('features', [])),
            review_group=classify(sid, script.get('features', []), script.get('readable', False))))
    quests = []
    for rid, refs in sorted(placed.items()):
        for ref in refs:
            if not ref.get('ownerGlobal'):
                continue
            obj = objects.get(rid, {})
            quests.append(dict(record_id=rid, type=obj.get('type', ''), name=obj.get('name', ''),
                ref_id=ref['refId'], cell_id=ref['cellId'], quest_permission=ref['ownerGlobal'],
                npc_owner=ref.get('ownerNpcId', ''), faction_owner=ref.get('ownerFactionId', '')))
    summary = dict(content_files=manifest, encoding=encoding, item_records=len(items),
        scripted_item_records=len(rows), scripts=len(script_rows),
        protected_scripted_item_records=sum(row['protected_world_references'] > 0 for row in rows),
        protected_scripted_references=len(protected),
        scripted_container_records=len(container_rows),
        container_scripts=len({row['script_id'] for row in container_rows}),
        protected_scripted_containers=sum(row['protected_world_references'] > 0 for row in container_rows),
        protected_container_references=len(container_refs),
        groups=dict(sorted(Counter(row['review_group'] for row in rows).items())),
        quest_permission_references=len(quests),
        quest_permission_types=dict(sorted(Counter(row['type'] for row in quests).items())),
        magic_scroll_records=sum(item['magic_scroll'] for item in items.values()),
        scope='Winning TES3 content and direct placements/inventory holders; not current-save or Lua LOAD/spawn state',
        status='AUDITED STATIC DATA; classifications do not enable runtime handling or prove native quest compatibility')
    return summary, rows, script_rows, protected, quests, container_rows, container_refs


def write_csv(path, rows, fields):
    with path.open('w', encoding='utf-8', newline='') as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    paths, encoding = config_files(args.config)
    summary, items, scripts, protected, quests, containers, container_refs = inspect(paths, encoding)
    args.output.mkdir(parents=True, exist_ok=True)
    for name, rows in [('items', items), ('scripts', scripts), ('protected_references', protected),
                       ('quest_permissions', quests), ('containers', containers), ('container_references', container_refs)]:
        write_csv(args.output / (name + '.csv'), rows, TABLE_FIELDS[name])
    (args.output / 'manifest.json').write_text(json.dumps(summary, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({k: v for k, v in summary.items() if k not in {'content_files', 'scope', 'status'}}, ensure_ascii=False))


if __name__ == '__main__':
    main()
