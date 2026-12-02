"""Check the worn part references and the skinned panels OpenMW filters by name."""
from build_clothing_fitting_records import ADDONS, ROOT, DRESSES, CLOTHING_DATA, fitting_records
from build_ingredient_harvest_patch import records
from requiem_body import _native_surface_blocks


def female_parts(record):
    parts = {}
    for tag, value in record.fields:
        if tag == 'INDX':
            slot, = value
        elif tag == 'CNAM':
            assert slot not in parts, record.rid
            parts[slot] = value.rstrip(b'\0').decode('ascii')
    return parts


def test_clothing_layers():
    dress_ids = {item for item, *_ in DRESSES}
    for addon in ADDONS:
        expected = {(r.kind, r.rid): r for r in fitting_records(addon == 'Requiem_EN.omwaddon')}
        installed = {}
        for record in records(ROOT / addon):
            if record.kind in (b'CLOT', b'BODY') and (record.kind, record.rid) in expected:
                key = record.kind, record.rid
                assert key not in installed and record.payload == expected[key].payload, key
                installed[key] = record
        assert installed.keys() == expected.keys(), addon
        for (kind, item), record in installed.items():
            if kind != b'CLOT':
                continue
            parts = female_parts(record)
            garment_type = CLOTHING_DATA.unpack(dict(record.fields)['CTDT'])[0]
            if garment_type == 7 and item not in dress_ids:
                assert set(parts) == {5}, item
            elif item == 'req_mab_wrap_tunic':
                assert garment_type == 2 and set(parts) == {3, 5}
                for slot, body_id in parts.items():
                    body = dict(installed[b'BODY', body_id].fields)
                    assert body['BYDT'][0] == {3: 3, 5: 4}[slot]
                    assert body['MODL'] == b'Requiem\\Mabrigash\\tunic.nif\0'

    mesh = ROOT / 'meshes/Requiem/Mabrigash/tunic.nif'
    shapes = _native_surface_blocks(mesh.read_bytes())['shapes']
    groups = {'Chest': set(), 'Groin': set()}
    for name in shapes:
        prefix, part, suffix = name.split(' ', 2)
        assert prefix == 'Tri' and suffix.startswith('1 Requiem Mabrigash ')
        groups[part].add(suffix.split()[-1])
    assert groups['Groin'] == {'left_panel', 'right_panel', 'apronL', 'apronR', 'wine_end', 'sash_end'}
    assert {'cloth', 'sash', 'strap', 'clasp'} <= groups['Chest']


if __name__ == '__main__':
    test_clothing_layers()
    print('PASS: installed clothing layers, native skirt references and Mabrigash hem filters.')
