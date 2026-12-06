"""Install the current clothing fitting records into each Requiem language addon."""
import re
from pathlib import Path
from struct import Struct

from build_ingredient_harvest_patch import ADDONS, Record, header_count, records, sub

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'docs/assets/character_visuals'
DRESSES = (
    ('req_redoran_n3_gown', 'RedoranCourt/ceremonial_gown.nif', 'Торжественное платье Редорана', 'Redoran ceremonial gown'),
    ('req_tel_n3_gown', 'TelvanniCourt/ceremonial_gown.nif', 'Торжественное платье Телванни', 'Telvanni ceremonial gown'),
    ('req_ahem_robert_wrap', 'Ahemmusa/wrapped.nif', 'Платье Ахеммуза с обмоткой', 'Ahemmusa dress with hip wrap'),
    ('req_ahem_robert_linen', 'Ahemmusa/plain.nif', 'Льняное платье Ахеммуза', 'Ahemmusa linen dress'),
)
RITUAL_ROBES = (
    ('req_ash_wise_robe', 'wise_woman', 'Мантия шаманки', "Wise woman's robe"),
    ('req_mab_seer_robe', 'mabrigash_seer', 'Мантия провидицы мабригаш', "Mabrigash seer's robe"),
)
TELVANNI_TOWN = (
    ('req_tel_t1_skirt', 'skirt', 'Повседневная юбка Телванни', 'Telvanni everyday skirt'),
)
ZAINAB = (
    ('req_zainab_camp_skirt', 'skirt', 'Тканая юбка Зайнаб', 'Zainab woven skirt'),
    ('req_zainab_linen_shirt', 'blouse', 'Светлая рубаха Зайнаб', 'Zainab linen shirt'),
    ('req_zainab_wrap_tunic', 'layered', 'Рубаха с туникой Зайнаб', 'Zainab shirt with wrap tunic'),
)
URSHILAKU = (
    ('req_ursh_wrap_tunic', 'tunic', 'Туника Уршилаку с запахом', 'Urshilaku wrap tunic'),
    ('req_ursh_wrap_skirt', 'skirt', 'Запашная юбка Уршилаку', 'Urshilaku wrap skirt'),
)
HLAALU = (
    ('req_hlaalu_town_skirt', 'skirt', 'Повседневная юбка Хлаалу', 'Hlaalu everyday skirt'),
)
MABRIGASH = (
    ('req_mab_wrap_tunic', 'tunic', 'Запашная туника мабригаш', 'Mabrigash wrap tunic'),
)
GRAZELANDS = (
    ('req_graz_road_trousers', 'trousers', 'Дорожные штаны Грейзленда', 'Grazelands road trousers'),
    ('req_graz_road_tunic', 'road_tunic', 'Дорожная туника Грейзленда', 'Grazelands road tunic'),
)
ROAD_OUTFITS = {
    'Grazelands': ('graz', (
        ('shoes', 'Дорожные башмаки Грейзленда', 'Grazelands road shoes'),
    )),
    'AshRoad': ('ash', (
        ('coat', 'Дорожное пальто Пепельных земель', 'Ashlands road coat'),
        ('trousers', 'Штаны путника Пепельных земель', 'Ashlands travel trousers'),
        ('boots', 'Сапоги с пепельными обмотками', 'Ashlands gaitered boots'),
        ('headwrap', 'Дорожный платок Пепельных земель', 'Ashlands road headwrap'),
    )),
    'CoastRoad': ('coast', (
        ('tunic', 'Запашная рубаха побережья', 'Coastal wrap shirt'),
        ('trousers', 'Дорожные штаны побережья', 'Coastal road trousers'),
        ('boots', 'Прибрежные полусапоги', 'Coastal short boots'),
    )),
}
# Native item subtype and (worn part, BODY mesh part).
ROAD_PARTS = {
    'coat': (2, ((3, 3), (5, 4))),
    'tunic': (2, ((3, 3), (5, 4))),
    'trousers': (0, ((4, 4),)),
    'boots': (1, ((15, 9), (16, 9))),
    # The Helmet slot supplies the gameplay slot and Hair supplies the cloth.
    'headwrap': (0, ((1, 1),)),
}
ROAD_PARTS['shoes'] = ROAD_PARTS['boots']
TOPS_WITH_SKIRT_PANELS = {'req_mab_wrap_tunic', 'req_graz_road_tunic'}
CLOTHING_DATA = Struct('<IfHH')  # native type, weight, value, enchantment capacity
ARMOR_DATA = Struct('<IfIIII')  # type, weight, value, health, enchantment capacity, armor rating
SKIRT_PART = b'\x05'  # worn part; the attached BODY still uses the Groin mesh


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
        dresses.append(edited(templates[b'BODY'], {'NAME': body_id, 'MODL': ('Requiem\\' + mesh.replace('/', '\\')).encode('ascii') + b'\0'}))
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
    for item_id, mesh, ru, en in RITUAL_ROBES:
        body_id = (item_id + '_f\0').encode('ascii')
        fittings.append(edited(templates[b'BODY'], {
            'NAME': body_id, 'MODL': f'Requiem\\RitualRobes\\{mesh}.nif\0'.encode(),
            'BYDT': bytes((3, 0, 1, 1)),
        }))
        # Stock common_robe_04 supplies the ordinary robe values and male appearance.
        fields = [
            ('NAME', (item_id + '\0').encode()), ('MODL', b''),
            ('FNAM', (en if english else ru).encode('cp1251') + b'\0'),
            ('CTDT', CLOTHING_DATA.pack(4, 3.0, 2, 10)),
            ('ITEX', f'Requiem\\RitualRobes\\{mesh}.dds\0'.encode()),
            ('INDX', b'\x03'), ('BNAM', b'c_m_robe_common_4\0'), ('CNAM', body_id),
        ]
        fittings.append(Record(b'CLOT', b''.join(sub(tag, value) for tag, value in fields)))
    shirt_records = {
        r.kind: r for r in base
        if r.kind in (b'BODY', b'CLOT') and r.rid in ('req_erab_work_shirt', 'req_erab_work_shirt_f')
    }
    trouser_records = {r.kind: r for r in base if r.kind in (b'BODY', b'CLOT')
                       and r.rid in ('req_erab_work_pants', 'req_erab_work_pants_f')}
    patterns = {'skirt': templates, 'trousers': trouser_records}
    for camp, garments in [('TelvanniTown', TELVANNI_TOWN), ('Zainab', ZAINAB), ('Urshilaku', URSHILAKU),
                           ('Mabrigash', MABRIGASH), ('Grazelands', GRAZELANDS), ('Hlaalu', HLAALU)]:
        for item_id, mesh, ru, en in garments:
            pattern = patterns.get(mesh, shirt_records)
            body_id = (item_id + '_f').encode('ascii') + b'\0'
            fittings.append(edited(pattern[b'BODY'], {
                'NAME': body_id, 'MODL': f'Requiem\\{camp}\\{mesh}.nif'.encode('ascii') + b'\0',
            }))
            fields = {
                'NAME': item_id.encode('ascii') + b'\0', 'CNAM': body_id,
                'FNAM': (en if english else ru).encode('cp1251') + b'\0',
            }
            if mesh == 'skirt':
                fields['INDX'] = SKIRT_PART
            item = edited(pattern[b'CLOT'], fields)
            if item_id in TOPS_WITH_SKIRT_PANELS:
                hem_id = (item_id + '_hem_f').encode('ascii') + b'\0'
                fittings.append(edited(templates[b'BODY'], {
                    'NAME': hem_id, 'MODL': f'Requiem\\{camp}\\{mesh}.nif\0'.encode('ascii'),
                }))
                item = Record(item.kind, item.payload + sub('INDX', SKIRT_PART)
                              + sub('CNAM', hem_id), item.unknown, item.flags)
            fittings.append(item)
    outfits = [
        (folder, f'req_{prefix}_road_{mesh}', mesh, ru, en, ROAD_PARTS[mesh])
        for folder, (prefix, garments) in ROAD_OUTFITS.items()
        for mesh, ru, en in garments
    ]
    hlaalu_shoes = (
        ('work_shoes', 'Рабочие башмаки Хлаалу', 'Hlaalu work shoes', ROAD_PARTS['shoes'][1]),
        # Robert stores both bare feet in Right Foot. Attach both leather uppers
        # and soles through Left Foot so the actor supplies the exposed skin.
        ('dress_shoes', 'Туфли Хлаалу с язычком', 'Hlaalu tongue shoes', ((16, 9),)),
        ('daily_shoes', 'Повседневные туфли Хлаалу', 'Hlaalu everyday shoes', ((16, 9),)),
        ('ceremony_shoes', 'Туфли Хлаалу с перемычкой', 'Hlaalu strap shoes', ((16, 9),)),
        ('reception_shoes', 'Туфли Хлаалу с фигурной строчкой', 'Hlaalu fan-stitched shoes', ((16, 9),)),
        ('sandals', 'Повседневные сандалии Хлаалу', 'Hlaalu everyday sandals', ((16, 9),)),
    )
    for mesh, ru, en, parts in hlaalu_shoes:
        outfits.append(('Hlaalu', f'req_hlaalu_{mesh}', mesh, ru, en,
                        (1, parts)))
    for folder, prefix, mesh, ru, en in (
        ('Hlaalu', 'hlaalu', 'gala_shoes', 'Парадные туфли Хлаалу', 'Hlaalu gala shoes'),
        ('RedoranTown', 'redoran', 'gala_shoes', 'Парадные туфли Редорана', 'Redoran gala shoes'),
        ('TelvanniTown', 'tel', 'gala_shoes', 'Парадные туфли Телванни', 'Telvanni gala shoes'),
        ('TelvanniTown', 'tel', 'court_slippers', 'Парчовые туфли Телванни', 'Telvanni brocade slippers'),
        ('RedoranTown', 'redoran', 'artisan_boots', 'Рабочие ботинки Редорана', 'Redoran artisan boots'),
        ('RedoranTown', 'redoran', 'everyday_boots', 'Повседневные ботинки Редорана', 'Redoran everyday boots'),
        ('RedoranTown', 'redoran', 'n1_noble_shoes', 'Туфли Редорана с продольным швом', 'Redoran centre-seam shoes'),
        ('RedoranTown', 'redoran', 'n2_reception', 'Туфли Редорана с перемычкой', 'Redoran saddle shoes'),
        ('RedoranTown', 'redoran', 'n3_ceremony', 'Туфли Редорана с двойной строчкой', 'Redoran double-stitched shoes'),
        ('RedoranTown', 'redoran', 'dress_shoes', 'Туфли Редорана с отрезным мыском', 'Redoran cap-toe shoes'),
        ('TelvanniTown', 'tel', 't1_shoes', 'Повседневные туфли Телванни', 'Telvanni everyday shoes'),
        ('TelvanniTown', 'tel', 't2_work_shoes', 'Рабочие башмаки Телванни', 'Telvanni work shoes'),
        ('TelvanniTown', 'tel', 't3_dress_shoes', 'Туфли Телванни с накладной пяткой', 'Telvanni counter-stitched shoes'),
        ('TelvanniTown', 'tel', 'n1_daily_shoes', 'Туфли Телванни с глубоким вырезом', 'Telvanni low-cut shoes'),
        ('TelvanniTown', 'tel', 'n2_reception', 'Туфли Телванни с тиснением', 'Telvanni embossed shoes'),
        ('TelvanniTown', 'tel', 'n3_ceremony', 'Туфли Телванни со складками', 'Telvanni pleated shoes'),
    ):
        outfits.append((folder, f'req_{prefix}_{mesh}', mesh, ru, en,
                        (1, ((16, 9),))))
    for folder, item_id, mesh, ru, en, (subtype, parts) in outfits:
        pattern = trouser_records if mesh == 'trousers' else shirt_records
        _, weight, value, capacity = CLOTHING_DATA.unpack(dict(pattern[b'CLOT'].fields)['CTDT'])
        headwear = mesh == 'headwrap'
        data = (('AODT', ARMOR_DATA.pack(subtype, weight, value, 1, capacity, 0)) if headwear
                else ('CTDT', CLOTHING_DATA.pack(subtype, weight, value, capacity)))
        name = en if english else ru
        fields = [
            ('NAME', item_id.encode() + b'\0'), ('MODL', b''),
            ('FNAM', name.encode('cp1251') + b'\0'),
            data,
            ('ITEX', f'Requiem\\{folder}\\{mesh}.dds\0'.encode()),
        ]
        for worn_part, body_part in parts:
            body_id = f'{item_id}_{worn_part}_f'.encode() + b'\0'
            body = edited(pattern[b'BODY'], {
                'NAME': body_id, 'MODL': f'Requiem\\{folder}\\{mesh}.nif\0'.encode(),
                'BYDT': bytes((body_part, 0, 1, 2 if headwear else 1)),
            })
            fittings.append(body)
            fields.append(('INDX', bytes((worn_part,))))
            if headwear:
                fields.append(('BNAM', body_id))
            elif subtype == 1 and folder in ('Hlaalu', 'RedoranTown', 'TelvanniTown'):
                male_id = f'{item_id}_{worn_part}_m\0'.encode()
                fittings.append(edited(body, {
                    'NAME': male_id, 'BYDT': bytes((body_part, 0, 0, 1)),
                }))
                fields.append(('BNAM', male_id))
            fields.append(('CNAM', body_id))
        fittings.append(Record(b'ARMO' if headwear else b'CLOT', b''.join(sub(tag, data) for tag, data in fields)))
    # All fittings use the ground mesh and icon alongside their authored body mesh.
    bodies = {r.rid: dict(r.fields)['MODL'] for r in fittings if r.kind == b'BODY'}
    for index, item in enumerate(fittings):
        if item.kind in (b'CLOT', b'ARMO'):
            part = dict(item.fields)['CNAM'].rstrip(b'\0').decode('ascii')
            stem = bodies[part].removesuffix(b'.nif\0')
            fittings[index] = edited(item, {'MODL': stem + b'_ground.nif\0', 'ITEX': stem + b'.dds\0'})
    # The same authored Pants entries supply the inventory label and select the outer layer.
    categories = (ROOT / 'scripts/Requiem/clothing_categories.lua').read_text()
    wide_pants = set(re.findall(r"^\s*(\w+)\s*=\s*'Pants',", categories, re.MULTILINE))
    for index, garment in enumerate(fittings):
        if garment.kind != b'CLOT' or garment.rid not in wide_pants:
            continue
        fields = dict(garment.fields)
        native_type, weight, value, capacity = CLOTHING_DATA.unpack(fields['CTDT'])
        if native_type != 0 or [v for k, v in garment.fields if k == 'INDX'] != [bytes((4,))]:
            raise ValueError(f'{garment.rid}: expected trousers using one Groin body part')
        fittings[index] = edited(garment, {
            'CTDT': CLOTHING_DATA.pack(7, weight, value, capacity),
            'INDX': SKIRT_PART,
        })
        wide_pants.remove(garment.rid)
    if wide_pants:
        raise ValueError(f'Missing wide trousers: {sorted(wide_pants)}')
    return fittings


def install(path, fittings):
    current = list(records(path))
    keys = {(r.kind, r.rid) for r in fittings}
    keys.update(((b'BODY', 'req_ash_road_headwrap_2_f'), (b'CLOT', 'req_ash_road_headwrap')))
    keys.update((b'BODY', f'req_hlaalu_dress_shoes_15_{sex}') for sex in ('f', 'm'))
    # Both mantles now live in their shirts' Chest meshes.
    for prefix in ('graz', 'coast'):
        mantle = f'req_{prefix}_road_mantle'
        keys.update(((b'CLOT', mantle), (b'BODY', mantle + '_2_f')))
    kept = [r for r in current[1:] if r.kind not in (b'BODY', b'CLOT', b'ARMO') or (r.kind, r.rid) not in keys]
    updated = kept + fittings
    output = header_count(current[0], len(updated)).raw + b''.join(r.raw for r in updated)
    if path.read_bytes() != output:
        temp = path.with_suffix('.omwaddon.fitting-tmp')
        temp.write_bytes(output)
        temp.replace(path)


if __name__ == '__main__':
    for name in ADDONS:
        install(ROOT / name, fitting_records(name == 'Requiem_EN.omwaddon'))
