"""Remove only the native Enchanting service bit in Requiem's language addons."""
import argparse
import struct
from pathlib import Path

from build_ingredient_harvest_patch import Record, header_count, records, sub

ROOT = Path(__file__).resolve().parents[1]
ENCHANTING = 0x10000
# NPC overrides include the localized display name. Store them in the selected
# language addon so the main addon cannot overwrite it in either load order.
NAMES = {
    'crulius pontanian': ('Крулиус Понтаниан', 'Crulius Pontanian'),
    'sauleius cullian': ('Саулейус Куллиан', 'Sauleius Cullian'),
    'felayn andral': ('Фелайн Андрал', 'Felayn Andral'),
    'ilen faveran': ('Илен Фаверан', 'Ilen Faveran'),
    'llandris thirandus': ('Лландрис Тирандус', 'Llandris Thirandus'),
    'miraso seran': ('Мирасо Серан', 'Miraso Seran'),
    'ureso drath': ('Уресо Драт', 'Ureso Drath'),
    'qorwynn': ('Куорвинн', 'Qorwynn'),
    'todd': ('Супертестовый парень Тодда', "Todd's Super Tester Guy"),
}


def npc_id(record):
    if record.kind == b'NPC_':
        return dict(record.fields)['NAME'].rstrip(b'\0').decode('cp1251').lower()


def override(source, display_name):
    values = dict(source.fields)
    if values['FLAG'][0] & 0x10:
        raise ValueError(f'{npc_id(source)} inherits class services')
    ai = values['AIDT']
    services, = struct.unpack_from('<I', ai, 8)
    fields = {'AIDT': ai[:8] + struct.pack('<I', services & ~ENCHANTING) + ai[12:],
              'FNAM': display_name.encode('cp1251') + b'\0'}
    payload = b''.join(sub(tag, fields.get(tag, value)) for tag, value in source.fields)
    return Record(source.kind, payload, source.unknown, source.flags)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('morrowind_esm', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    sources = {npc_id(r): r for r in records(args.morrowind_esm) if npc_id(r) in NAMES}
    if sources.keys() != NAMES.keys():
        raise ValueError(f'Missing source NPCs: {NAMES.keys() - sources.keys()}')
    for key, record in sources.items():
        services, = struct.unpack_from('<I', dict(record.fields)['AIDT'], 8)
        if not services & ENCHANTING:
            raise ValueError(f'{key} has no source enchanting service')
    for column, locale in enumerate(('RU', 'EN')):
        path = ROOT / f'Requiem_{locale}.omwaddon'
        old = list(records(path))
        body, seen = [], set()
        for record in old[1:]:
            key = npc_id(record)
            if key in NAMES:
                if key in seen:
                    raise ValueError(f'{path.name} has duplicate records for {key}')
                seen.add(key)
                record = override(record, NAMES[key][column])
            body.append(record)
        body.extend(override(sources[key], names[column]) for key, names in NAMES.items() if key not in seen)
        data = header_count(old[0], len(body)).raw + b''.join(r.raw for r in body)
        if data != path.read_bytes():
            if args.check:
                raise SystemExit(f'{path.name} needs regeneration')
            path.write_bytes(data)
        print(f'{path.name}: {len(NAMES)} native enchanting exclusions')


if __name__ == '__main__':
    main()
