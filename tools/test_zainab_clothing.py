"""Check that adding the Zainab tunic preserves the complete wearable shirt."""
from pathlib import Path

from build_clothing_fitting_records import ADDONS, CLOTHING_DATA, ROOT, ZAINAB
from build_ingredient_harvest_patch import records
from build_offhand_throw_animation import Reader
from requiem_body import _native_surface_blocks


def shirt_surface(layout, name):
    shape = layout['shapes'][name]
    blocks = layout['records']
    skin = layout['instances'][shape['instance']]
    properties = []
    for index in shape['properties']:
        raw = blocks[index]
        if layout['kinds'][index] == 'NiTexturingProperty':
            reader = Reader(raw)
            reader.string()  # block type
            reader.string()  # property name
            reader.take('iiHIII')  # object links, flags, apply mode, count, base map present
            offset = reader.pos
            source = reader.take('i')
            assert layout['kinds'][source] == 'NiSourceTexture'
            properties.append((raw[:offset], blocks[source], raw[reader.pos:]))
        else:
            properties.append(raw)
    return (blocks[shape['geometry']], blocks[skin['data']],
            [layout['nodes'][i] for i in skin['links']], properties)


def test_zainab_clothing():
    directory = ROOT / 'meshes/Requiem/Zainab'
    shirt = _native_surface_blocks((directory / 'blouse.nif').read_bytes())
    layered = _native_surface_blocks((directory / 'layered.nif').read_bytes())
    assert shirt['shapes'] and shirt['shapes'].keys() < layered['shapes'].keys()
    sash_and_ties = {'Tri Chest 1 Requiem Zainab 08', 'Tri Chest 1 Requiem Zainab 11'}
    assert sash_and_ties <= shirt['shapes'].keys(), 'The linen shirt must include its sash and ties'
    for name in shirt['shapes']:
        assert shirt_surface(shirt, name) == shirt_surface(layered, name), name

    for addon in ADDONS:
        parts = {}
        for record in records(ROOT / addon):
            if record.kind in (b'CLOT', b'BODY') and record.rid.startswith('req_zainab_'):
                assert record.rid not in parts
                parts[record.rid] = dict(record.fields)
        assert len(parts) == 6
        for item, mesh, ru, en in ZAINAB:
            clothing = parts[item]
            body = parts[item + '_f']
            is_skirt = mesh == 'skirt'
            assert CLOTHING_DATA.unpack(clothing['CTDT'])[0] == (7 if is_skirt else 2)
            assert clothing['INDX'] == bytes([5 if is_skirt else 3])
            assert clothing['CNAM'] == body['NAME']
            assert clothing['FNAM'].rstrip(b'\0').decode('cp1251') == (en if addon == 'Requiem_EN.omwaddon' else ru)
            path = Path(body['MODL'].rstrip(b'\0').decode('ascii').replace('\\', '/'))
            assert ROOT / 'meshes' / path == directory / (mesh + '.nif')
            assert (directory / (mesh + '.nif')).is_file()


if __name__ == '__main__':
    test_zainab_clothing()
    print('PASS: common Zainab shirt geometry, UVs, skin and materials; three localized items.')
