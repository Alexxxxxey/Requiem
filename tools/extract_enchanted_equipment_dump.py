#!/usr/bin/env python3
"""Complete startup log -> JSON/Lua/CSV snapshot; never overwrites original or manual data."""
import argparse
import csv
import json
from pathlib import Path
from extract_morrowind_enchanted_items import lua_document

MARKER = '[Requiem:EnchantedEquipment] '


def parse_log(path, expected):
    header, rows, complete = None, {}, None
    for line in path.read_text(encoding='utf-8').splitlines():
        if MARKER not in line:
            continue
        action, payload = line.split(MARKER, 1)[1].split('|', 1)
        value = json.loads(payload)
        if action == 'BEGIN':
            header, rows, complete = value, {}, None
            if header['schemaVersion'] != 1 or header['source'] != expected['source']:
                raise ValueError('Snapshot source/schema mismatch')
        elif action == 'ERROR':
            raise ValueError('Runtime export error: ' + payload)
        elif action == 'ITEM':
            if header is None or complete is not None:
                raise ValueError('Item outside snapshot')
            key = value['id'].lower()
            if key in rows or key not in expected['items']:
                raise ValueError('Duplicate/unexpected item: ' + key)
            if value['recordType'] != expected['items'][key]['baseRecord']['recordType']:
                raise ValueError('Record type mismatch: ' + key)
            if value.get('enchantment'):
                ench = value['enchantment']
                if ench['effectCount'] == 0 and ench['effects'] == {}:
                    ench['effects'] = []
                if not isinstance(ench['effects'], list) or len(ench['effects']) != ench['effectCount']:
                    raise ValueError('Effect count mismatch: ' + key)
            rows[key] = value
        elif action == 'END':
            if header is None or complete is not None or value['failed']:
                raise ValueError('Invalid snapshot end')
            if value['count'] != len(rows) or header['count'] != len(rows) or set(rows) != set(expected['items']):
                raise ValueError('Incomplete snapshot')
            complete = {'schemaVersion': 1, 'source': header, 'items': dict(sorted(rows.items()))}
        else:
            raise ValueError('Unknown snapshot marker: ' + action)
    if complete is None:
        raise ValueError('No complete final snapshot; restart/export again')
    return complete


def write_snapshot(data, source, reviews, output):
    for key, row in data['items'].items():
        row['requiem'] = reviews[key]
        row['original'] = source['items'][key]
    output.mkdir(parents=True, exist_ok=True)
    (output / 'catalog.json').write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')
    (output / 'catalog.lua').write_text(lua_document(data))
    for filename, scrolls in [('equipment.csv', False), ('scrolls.csv', True)]:
        with (output / filename).open('w', encoding='utf-8-sig', newline='') as stream:
            writer = csv.writer(stream)
            writer.writerow(['id','category','name','record','enchantment','existingClassification','requiem','original'])
            for row in data['items'].values():
                if (row['category'] == 'scroll') != scrolls:
                    continue
                writer.writerow([row['id'], row['category'], row['record']['name']] +
                    [json.dumps(row.get(k), ensure_ascii=False) for k in
                     ['record','enchantment','existingClassification','requiem','original']])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('log', type=Path)
    parser.add_argument('--source', type=Path, default=Path('docs/data/morrowind_enchanted_items/catalog.json'))
    parser.add_argument('--reviews', type=Path, default=Path('tools/morrowind_enchanted_item_reviews.json'))
    parser.add_argument('--output', type=Path, default=Path('docs/data/morrowind_enchanted_items/runtime'))
    args = parser.parse_args()
    if args.output.resolve() == args.source.parent.resolve():
        raise ValueError('Runtime output must not overwrite the original source catalog')
    source = json.loads(args.source.read_text())
    data = parse_log(args.log, source)
    write_snapshot(data, source, json.loads(args.reviews.read_text()), args.output)
    print(f"Complete snapshot: {len(data['items'])} records -> {args.output}")


if __name__ == '__main__':
    main()
