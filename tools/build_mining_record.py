#!/usr/bin/env python3
"""Add only Requiem's own coal container, preserving every unrelated record byte.

Source mods/resources are read-only. The model is a Tribunal asset reference;
there is no SimplyMining master, copied mesh or placed world reference.
"""
import argparse
import json
from pathlib import Path
import struct
from build_ingredient_harvest_patch import Record, records, sub, header_count

ROOT = Path(__file__).resolve().parents[1]
RID = 'requiem_coal_vein'
MODEL = 'i\\Contain_rock_Apy_09.NIF'
ADDONS = ('Requiem.omwaddon', 'Requiem_RU.omwaddon', 'Requiem_EN.omwaddon')


def coal_record(english=False):
    name = 'Coal Vein' if english else 'Угольная жила'
    fields = [('NAME', RID.encode('ascii') + b'\0'),
              ('MODL', MODEL.encode('ascii') + b'\0'),
              ('FNAM', name.encode('cp1251') + b'\0'),
              ('CNDT', struct.pack('<f', 0)),
              ('FLAG', struct.pack('<I', 0x8 | 0x1))]  # Mandatory bit 8 + Organic; Respawn bit 2 absent.
    return Record(b'CONT', b''.join(sub(tag, value) for tag, value in fields))


def build(path, english=False):
    original = list(records(path))
    if not original or original[0].kind != b'TES3':
        raise ValueError('Missing TES3 header')
    retained = [r for r in original[1:] if not (r.kind == b'CONT' and r.rid == RID)]
    return header_count(original[0], len(retained) + 1).raw + b''.join(
        r.raw for r in retained + [coal_record(english)])


def audit_sources(config):
    """Recheck the explicit catalog against currently loaded independent records."""
    from build_property_catalog import config_files
    paths, _ = config_files(config)
    winning = {}
    for path in paths:
        if path.name.startswith('Requiem') or path.name.lower().startswith('simplymining'):
            continue
        for record in records(path):
            if record.kind in (b'CONT', b'WEAP', b'INGR'):
                winning[record.rid] = record
    metadata = json.loads((ROOT / 'tools/mining_sources.json').read_text())
    for row in metadata['veins']:
        record = winning[row['id']]
        fields = dict(record.fields)
        if record.kind != b'CONT' or fields.get('SCRI') or fields['MODL'].rstrip(b'\0').decode('ascii') != row['model']:
            raise ValueError(f"Source vein changed: {row['id']}")
    for rid in metadata['materials'].values():
        if winning[rid].kind != b'INGR':
            raise ValueError(f'Not independent raw material: {rid}')
    for rid in metadata['pickaxes']:
        if winning[rid].kind != b'WEAP':
            raise ValueError(f'Not a weapon: {rid}')
    # Tribunal's source confirms the model exists independently of SimplyMining.
    if dict(winning['rock_adam_py09'].fields)['MODL'].rstrip(b'\0').decode('ascii').lower() != MODEL.lower():
        raise ValueError('Coal model reference no longer matches Tribunal')
    print(f"Independent sources verified: {len(metadata['veins'])} veins, {len(metadata['pickaxes'])} pickaxes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--audit-config', type=Path)
    args = parser.parse_args()
    if args.audit_config:
        audit_sources(args.audit_config)
    pending = []
    for name in ADDONS:
        path = args.root / name
        output = build(path, name == 'Requiem_EN.omwaddon')
        if args.check and output != path.read_bytes():
            raise ValueError(f'Stale own coal record: {name}')
        pending.append((path, output))
    if not args.check:
        for path, output in pending:
            path.write_bytes(output)
    print('Own coal record: ' + ('verified' if args.check else 'built'))


if __name__ == '__main__':
    main()
