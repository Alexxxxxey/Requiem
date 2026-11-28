"""Install the current Ashlander fitting records into each Requiem language addon."""
from pathlib import Path
from struct import Struct

from build_ingredient_harvest_patch import ADDONS, Record, header_count, records, sub

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'docs/assets/character_visuals'
DRESSES = (
    ('req_ahem_robert_wrap', 'wrapped.nif', 'Платье Ахеммуза с обмоткой', 'Ahemmusa dress with hip wrap'),
    ('req_ahem_robert_linen', 'plain.nif', 'Льняное платье Ахеммуза', 'Ahemmusa linen dress'),
)
ZAINAB = (
    ('req_zainab_camp_skirt', 'skirt', 'Тканая юбка Зайнаб', 'Zainab woven skirt'),
    ('req_zainab_linen_shirt', 'blouse', 'Светлая рубаха Зайнаб', 'Zainab linen shirt'),
    ('req_zainab_wrap_tunic', 'layered', 'Рубаха с туникой Зайнаб', 'Zainab shirt with wrap tunic'),
)
CLOTHING_DATA = Struct('<IfHH')  # native type, weight, value, enchantment capacity


def edited(source, fields):
    payload = b''.join(sub(tag, fields.get(tag, value)) for tag, value in source.fields)
    return Record(source.kind, payload, source.unknown, source.flags)


def fitting_records(english):
    template = ASSETS / 'clothing_blocks/long_dress_v1/openmw/LongDressFitting.omwaddon'
    templates = {r.kind: r for r in records(template) if r.kind in (b'BODY', b'CLOT')}
    clothing = templates[b'CLOT']
    native_type, weight, value, _ = CLOTHING_DATA.unpack(dict(clothing.fields)['CTDT'])
    dresses = []
    for item_id, mesh, ru, en in DRESSES:
        body_id = (item_id + '_f').encode('ascii') + b'\0'
        dresses.append(edited(templates[b'BODY'], {'NAME': body_id, 'MODL': ('Requiem\\Ahemmusa\\' + mesh).encode('ascii') + b'\0'}))
        dresses.append(edited(clothing, {
            'CTDT': CLOTHING_DATA.pack(native_type, weight, value, 0),
            'NAME': item_id.encode('ascii') + b'\0', 'CNAM': body_id,
            'FNAM': (en if english else ru).encode('cp1251') + b'\0',
        }))
    workwear = ASSETS / 'erabenimsun_work_clothes_v1/openmw'
    base = list(records(workwear / 'ErabenimsunWorkwear.omwaddon'))
    items = records(workwear / 'ErabenimsunWorkwear_EN.omwaddon') if english else base
    body_parts = []
    for slot in ('shirt', 'pants'):
        part = next(r for r in base if r.kind == b'BODY' and r.rid == f'req_erab_work_{slot}_f')
        mesh = f'Requiem\\Erabenimsun\\robert_{slot}.nif'
        body_parts.append(edited(part, {'MODL': mesh.encode('ascii') + b'\0'}))
    fittings = dresses + body_parts + [r for r in items if r.kind == b'CLOT']
    shirt_records = {
        r.kind: r for r in base
        if r.kind in (b'BODY', b'CLOT') and r.rid in ('req_erab_work_shirt', 'req_erab_work_shirt_f')
    }
    for item_id, mesh, ru, en in ZAINAB:
        pattern = templates if mesh == 'skirt' else shirt_records
        body_id = (item_id + '_f').encode('ascii') + b'\0'
        fittings.append(edited(pattern[b'BODY'], {
            'NAME': body_id, 'MODL': f'Requiem\\Zainab\\{mesh}.nif'.encode('ascii') + b'\0',
        }))
        fittings.append(edited(pattern[b'CLOT'], {
            'NAME': item_id.encode('ascii') + b'\0', 'CNAM': body_id,
            'FNAM': (en if english else ru).encode('cp1251') + b'\0',
        }))
    return fittings


def install(path, fittings):
    current = list(records(path))
    keys = {(r.kind, r.rid) for r in fittings}
    kept = [r for r in current[1:] if r.kind not in (b'BODY', b'CLOT') or (r.kind, r.rid) not in keys]
    updated = kept + fittings
    output = header_count(current[0], len(updated)).raw + b''.join(r.raw for r in updated)
    if path.read_bytes() != output:
        temp = path.with_suffix('.omwaddon.fitting-tmp')
        temp.write_bytes(output)
        temp.replace(path)


if __name__ == '__main__':
    for name in ADDONS:
        install(ROOT / name, fitting_records(name == 'Requiem_EN.omwaddon'))
