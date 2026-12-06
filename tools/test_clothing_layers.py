"""Check the worn part references and the skinned panels OpenMW filters by name."""
from collections import Counter, defaultdict
import json

import numpy as np

from audit_balmora_building_fit import vertical

from build_dark_seducer_blockout import export_body
from build_clothing_fitting_records import (
    ADDONS, ROOT, DRESSES, GRAZELANDS, ROAD_OUTFITS, RITUAL_ROBES, ARMOR_DATA, CLOTHING_DATA, fitting_records,
)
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


def check_sewn_mantle(mesh):
    """UV and material seams must close at vertices with identical skin weights."""
    panels = {'hood_lining', 'hood_welt', 'hood', 'mantle', 'woven_edge'}
    vertices = {}
    edges = Counter()
    face_count = 0
    for part in export_body(mesh, expected_mesh_count=None)['meshes']:
        if part['name'].split()[-1] not in panels:
            continue
        influences = [[] for _ in part['vertices']]
        for bone, rows in sorted(part['weights'].items()):
            for index, weight in rows:
                influences[index].append((bone, weight))
        indices = []
        for point, weights in zip(part['vertices'], influences):
            key = tuple(point), tuple(weights)
            indices.append(vertices.setdefault(key, len(vertices)))
        for tri in part['faces']:
            a, b, c = (indices[i] for i in tri)
            assert len({a, b, c}) == 3, part['name']
            edges.update(tuple(sorted(pair)) for pair in ((a, b), (b, c), (c, a)))
        face_count += len(part['faces'])

    assert set(edges.values()) == {1, 2}
    assert len(vertices) - len(edges) + face_count == 0
    neighbours = defaultdict(set)
    for (a, b), count in edges.items():
        if count == 1:
            neighbours[a].add(b)
            neighbours[b].add(a)
    assert all(len(adjacent) == 2 for adjacent in neighbours.values())
    remaining = set(neighbours)
    loops = 0
    while remaining:
        pending = [remaining.pop()]
        loops += 1
        while pending:
            adjacent = neighbours[pending.pop()] & remaining
            remaining.difference_update(adjacent)
            pending.extend(adjacent)
    assert loops == 2, 'The neckline and the lower hem are the only open edges'


def check_grazelands_sleeves(mesh):
    """Both upper sleeves follow the horizontal arm in the fitting rig's T-pose."""
    linen = next(part for part in export_body(mesh, expected_mesh_count=None)['meshes']
                 if part['name'].endswith(' linen'))
    for side in (-1, 1):
        # Compare the hanging edge under the upper arm to the adjacent forearm.
        # Allow ease of up to one forearm radius in the gathered linen.
        upper = [z for x, _, z in linen['vertices'] if 20 <= side * x < 30]
        forearm = [z for x, _, z in linen['vertices'] if 32 <= side * x < 38]
        radius = (max(forearm) - min(forearm)) / 2
        assert min(upper) >= min(forearm) - radius, f'Sagging upper sleeve on side {side}'


def rear_mantle_hem(mesh):
    """Height of the bottom edge at the centre back in the shared Robert bind pose."""
    parts = export_body(mesh, expected_mesh_count=None)['meshes']
    trim = next(part for part in parts if part['name'].endswith(' woven_edge'))
    return min(z for x, y, z in trim['vertices'] if abs(x) < 4 and y < 0)


def check_lowered_hood(mesh):
    """The centre of the lining must dip below and inside the turned rim."""
    panels = {}
    for part in export_body(mesh, expected_mesh_count=None)['meshes']:
        tag = part['name'].split()[-1]
        if tag in ('hood_lining', 'hood_welt'):
            panels[tag] = [v for v in part['vertices'] if abs(v[0]) < 1.6 and v[1] < 0]
    lining_floor = min(panels['hood_lining'], key=lambda v: v[2])
    rim = panels['hood_welt']
    assert max(v[2] for v in rim) - lining_floor[2] > 3, f'Flattened hood opening: {mesh}'
    assert lining_floor[1] - min(v[1] for v in rim) > 1.5, f'Missing hood recess: {mesh}'


def check_footwear_outsoles(mesh):
    """The full foot must sit above the shoe surface seen from below, through the arch too."""
    ref = ROOT / 'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'
    body = json.loads(ref.read_text())['meshes']
    # Robert's Right Foot body part contains the triangles for both feet.
    foot = next(part for part in body if part['name'] == 'Tri Right Foot')
    vertices = np.asarray(foot['vertices'])
    feet = vertices[np.asarray(foot['faces'])]
    shoes = export_body(mesh, expected_mesh_count=None)['meshes']
    for side, sign in [('Left', -1), ('Right', 1)]:
        triangles = feet[(feet[:, :, 0] * sign > 0).all(axis=1)]
        samples = np.unique(np.vstack((triangles.reshape(-1, 3), triangles.mean(axis=1)))[:, :2], axis=0)
        origin = np.full(len(samples), -np.inf)
        # The ankle may overhang the outsole in plan while still covered by the upper.
        cuts = ('outsole', 'vamp and quarters', 'split vamp', 'fan-seamed vamp', 'ceremonial vamp', 'plain split vamp',
                'ankle boot upper', 'dress vamp', 'stitched toe cap', 'work boot upper', 'reinforced toe', 'artisan upper', 'curved quarters',
                'low-cut upper', 'swept heel counter')
        shell_names = tuple(f'{side} {cut}' for cut in cuts)
        shell = np.concatenate([
            np.asarray(part['vertices'])[np.asarray(part['faces'])]
            for part in shoes if part['name'].endswith(shell_names)
        ])
        clearance = vertical(triangles, samples, origin) - vertical(shell, samples, origin)
        assert np.isfinite(clearance).all(), f'{side} foot visible beyond shoe silhouette'
        assert clearance.min() > 0, (side, 'foot through outsole', clearance.min())


def check_seer_bodice(mesh):
    """The cape can lift. The bodice may only open at the waist, neck and cuffs."""
    parts = export_body(mesh, expected_mesh_count=None)['meshes']
    bodice = next(part for part in parts if part['name'].endswith(' bodice'))
    points = [tuple(round(value, 4) for value in point) for point in bodice['vertices']]
    edges = Counter()
    for face in bodice['faces']:
        a, b, c = (points[index] for index in face)
        edges.update(tuple(sorted(edge)) for edge in ((a, b), (b, c), (c, a)))

    waist = min(z for x, y, z in points)
    wrist = max(abs(x) for x, y, z in points)
    openings = set()
    for (a, b), count in edges.items():
        if count != 1:
            continue
        if max(a[2], b[2]) < waist + 0.1:
            openings.add('waist')
        elif min(a[0], b[0]) > wrist - 0.5:
            openings.add('right cuff')
        elif max(a[0], b[0]) < -wrist + 0.5:
            openings.add('left cuff')
        else:
            assert max(abs(a[0]), abs(b[0])) < 6 and min(a[2], b[2]) > 110, (a, b)
            openings.add('neck')
    assert openings == {'waist', 'left cuff', 'right cuff', 'neck'}


def test_clothing_layers():
    dress_ids = {item for item, *_ in DRESSES}
    wide_pants = {'req_coast_road_trousers', 'req_ash_road_trousers'}
    for addon in ADDONS:
        expected = {(r.kind, r.rid): r for r in fitting_records(addon == 'Requiem_EN.omwaddon')}
        installed = {}
        for record in records(ROOT / addon):
            if record.kind in (b'CLOT', b'BODY'):
                assert record.rid not in {
                    'req_graz_road_mantle', 'req_graz_road_mantle_2_f',
                    'req_coast_road_mantle', 'req_coast_road_mantle_2_f',
                    'req_ash_road_headwrap_2_f',
                    'req_hlaalu_dress_shoes_15_f', 'req_hlaalu_dress_shoes_15_m',
                }, (addon, record.rid)
            if record.kind == b'CLOT':
                assert record.rid != 'req_ash_road_headwrap'
            if record.kind in (b'ARMO', b'CLOT', b'BODY') and (record.kind, record.rid) in expected:
                key = record.kind, record.rid
                assert key not in installed and record.payload == expected[key].payload, key
                installed[key] = record
        assert installed.keys() == expected.keys(), addon
        for item, mesh, ru, en in RITUAL_ROBES:
            robe = installed[b'CLOT', item]
            fields = dict(robe.fields)
            assert CLOTHING_DATA.unpack(fields['CTDT'])[0] == 4 and 'ENAM' not in fields
            assert fields['FNAM'][:-1].decode('cp1251') == (en if addon == 'Requiem_EN.omwaddon' else ru)
            assert (ROOT / 'icons' / fields['ITEX'][:-1].decode().replace('\\', '/')).is_file()
            assert female_parts(robe) == {3: item + '_f'}
            body = dict(installed[b'BODY', item + '_f'].fields)
            assert body['BYDT'] == bytes((3, 0, 1, 1))
            assert body['MODL'] == f'Requiem\\RitualRobes\\{mesh}.nif\0'.encode()
            model = ROOT / 'meshes/Requiem/RitualRobes' / (mesh + '.nif')
            shapes = _native_surface_blocks(model.read_bytes())['shapes']
            assert shapes and all(name.startswith('Tri Chest ') for name in shapes)
            panels = {name.split()[-1] for name in shapes}
            jewelry = {'necklace', 'ancestor_beads', 'ancestor_token', 'token_inset', 'beads', 'brow_band'}
            assert panels.isdisjoint(jewelry), (mesh, panels & jewelry)
            if mesh == 'mabrigash_seer':
                assert {'mantle_discs', 'disc_insets'} <= panels
        for folder, prefix, mesh, ru, en in (
            ('Hlaalu', 'hlaalu', 'work_shoes', 'Рабочие башмаки Хлаалу', 'Hlaalu work shoes'),
            ('Hlaalu', 'hlaalu', 'dress_shoes', 'Туфли Хлаалу с язычком', 'Hlaalu tongue shoes'),
            ('Hlaalu', 'hlaalu', 'daily_shoes', 'Повседневные туфли Хлаалу', 'Hlaalu everyday shoes'),
            ('Hlaalu', 'hlaalu', 'ceremony_shoes', 'Туфли Хлаалу с перемычкой', 'Hlaalu strap shoes'),
            ('Hlaalu', 'hlaalu', 'reception_shoes', 'Туфли Хлаалу с фигурной строчкой', 'Hlaalu fan-stitched shoes'),
            ('Hlaalu', 'hlaalu', 'sandals', 'Повседневные сандалии Хлаалу', 'Hlaalu everyday sandals'),
            ('TelvanniTown', 'tel', 't1_shoes', 'Повседневные туфли Телванни', 'Telvanni everyday shoes'),
            ('TelvanniTown', 'tel', 't2_work_shoes', 'Рабочие башмаки Телванни', 'Telvanni work shoes'),
            ('TelvanniTown', 'tel', 't3_dress_shoes', 'Туфли Телванни с накладной пяткой', 'Telvanni counter-stitched shoes'),
            ('TelvanniTown', 'tel', 'n1_daily_shoes', 'Туфли Телванни с глубоким вырезом', 'Telvanni low-cut shoes'),
            ('TelvanniTown', 'tel', 'n2_reception', 'Туфли Телванни с тиснением', 'Telvanni embossed shoes'),
            ('TelvanniTown', 'tel', 'n3_ceremony', 'Туфли Телванни со складками', 'Telvanni pleated shoes'),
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
        ):
            shoes = installed[b'CLOT', f'req_{prefix}_{mesh}']
            shoe_fields = dict(shoes.fields)
            assert CLOTHING_DATA.unpack(shoe_fields['CTDT'])[0] == 1
            assert shoe_fields['FNAM'][:-1].decode('cp1251') == (
                en if addon == 'Requiem_EN.omwaddon' else ru)
            male_parts = [value.rstrip(b'\0').decode() for tag, value in shoes.fields if tag == 'BNAM']
            slots = (15, 16) if mesh == 'work_shoes' else (16,)
            assert male_parts == [f'{shoes.rid}_{slot}_m' for slot in slots]
            for part in male_parts:
                fields = dict(installed[b'BODY', part].fields)
                assert fields['BYDT'] == bytes((9, 0, 0, 1))
                assert fields['MODL'] == f'Requiem\\{folder}\\{mesh}.nif\0'.encode()
            parts = female_parts(shoes)
            assert set(parts) == set(slots)
            worn = ROOT / f'meshes/Requiem/{folder}/{mesh}.nif'
            for part in parts.values():
                fields = dict(installed[b'BODY', part].fields)
                assert fields['BYDT'] == bytes((9, 0, 1, 1))
                assert fields['MODL'] == f'Requiem\\{folder}\\{mesh}.nif\0'.encode()
            names = _native_surface_blocks(worn.read_bytes())['shapes']
            if mesh == 'sandals':
                cuts = ('outsole', 'footbed', 'burnished edge', 'heel lift',
                        'fore strap', 'instep strap', 'heel sling', 'strap rivets')
                assert set(names) == {f'Tri Left Foot 1 Requiem Hlaalu {side} {cut}'
                                      for side in ('Right', 'Left') for cut in cuts}
            elif mesh in ('court_slippers', 'gala_shoes', 'dress_shoes', 'reception_shoes', 'ceremony_shoes', 'daily_shoes', 'everyday_boots', 'artisan_boots', 't1_shoes', 't2_work_shoes', 't3_dress_shoes', 'n1_daily_shoes', 'n2_reception', 'n3_ceremony', 'n1_noble_shoes'):
                details = {
                    'req_hlaalu_gala_shoes': ('ornamental facing', 'inner facing', 'clasp and setting'),
                    'req_redoran_gala_shoes': ('ornamental facing', 'inner facing', 'clasp and setting'),
                    'req_tel_court_slippers': ('low-cut upper', 'ornamental facing', 'clasp and setting'),
                    'req_tel_gala_shoes': ('ornamental facing', 'inner facing', 'clasp and setting'),
                    'req_hlaalu_dress_shoes': ('split vamp',),
                    'req_redoran_dress_shoes': ('dress vamp', 'stitched toe cap'),
                    'req_hlaalu_reception_shoes': ('fan-seamed vamp',),
                    'req_hlaalu_ceremony_shoes': ('ceremonial vamp', 'stitched saddle'),
                    'req_tel_t1_shoes': ('split vamp', 'instep saddle', 'inner facing', 'backstay'),
                    'req_tel_t2_work_shoes': ('artisan upper', 'curved quarters', 'inner facing', 'backstay'),
                    'req_tel_t3_dress_shoes': ('low-cut upper', 'swept heel counter', 'inner facing', 'backstay'),
                    'req_tel_n1_daily_shoes': ('low-cut upper', 'arched heel quarter', 'inner facing', 'backstay'),
                    'req_tel_n2_reception': ('low-cut upper', 'curved vamp panel', 'inner facing', 'backstay'),
                    'req_redoran_n1_noble_shoes': ('low-cut upper', 'centre-seamed vamp', 'inner facing', 'backstay'),
                    'req_redoran_n2_reception': ('low-cut upper', 'stitched saddle', 'inner facing', 'backstay'),
                    'req_redoran_n3_ceremony': ('low-cut upper', 'double-stitched vamp', 'inner facing', 'backstay'),
                    'req_tel_n3_ceremony': ('low-cut upper', 'shaped instep band', 'inner facing', 'backstay'),
                    'req_redoran_artisan_boots': ('work boot upper', 'reinforced toe', 'inner facing', 'backstay'),
                    'req_redoran_everyday_boots': ('ankle boot upper', 'inner facing', 'backstay'),
                    'req_hlaalu_daily_shoes': ('plain split vamp', 'inner facing'),
                }[shoes.rid]
                assert all(n.startswith('Tri Left Foot ') for n in names)
                for side in ('Left', 'Right'):
                    for cut in (*details, 'turned edge', 'outsole'):
                        assert any(n.endswith(f'{folder} {side} {cut}') for n in names)
                assert all('footlet' not in n for n in names)
            else:
                for side in ('Right', 'Left'):
                    assert any(n.startswith(f'Tri {side} Foot ') for n in names)
            for tag, folder in [('MODL', 'meshes'), ('ITEX', 'icons')]:
                asset = ROOT / folder / shoe_fields[tag][:-1].decode().replace('\\', '/')
                assert asset.is_file() and asset != worn
                if tag == 'MODL':
                    assert b'NiSkinInstance' not in asset.read_bytes()

        for folder, (prefix, garments) in ROAD_OUTFITS.items():
            for mesh, ru, en in garments:
                item = f'req_{prefix}_road_{mesh}'
                record = installed[b'ARMO' if mesh == 'headwrap' else b'CLOT', item]
                fields = dict(record.fields)
                assert fields['FNAM'][:-1].decode('cp1251') == (en if addon == 'Requiem_EN.omwaddon' else ru)
                assert (ROOT / 'icons' / fields['ITEX'][:-1].decode().replace('\\', '/')).is_file()
                subtype = CLOTHING_DATA.unpack(fields['CTDT'])[0] if mesh != 'headwrap' else None
                parts = female_parts(record)
                if mesh == 'headwrap':
                    assert ARMOR_DATA.unpack(fields['AODT']) == (0, 2.0, 4, 1, 20, 0)
                    assert set(parts) == {1} and fields['BNAM'] == fields['CNAM']
                    assert dict(installed[b'BODY', parts[1]].fields)['BYDT'] == bytes((1, 0, 1, 2))
                elif mesh in ('boots', 'shoes'):
                    assert subtype == 1 and set(parts) == {15, 16}
                elif item in wide_pants:
                    assert subtype == 7 and set(parts) == {5}
                    assert dict(installed[b'BODY', parts[5]].fields)['BYDT'][0] == 4
                elif mesh == 'trousers':
                    assert subtype == 0 and set(parts) == {4}
                else:
                    assert subtype == 2 and set(parts) == {3, 5}
                model = ROOT / 'meshes/Requiem' / folder / (mesh + '.nif')
                names = _native_surface_blocks(model.read_bytes())['shapes']
                for slot, part in parts.items():
                    prefix_name = {1: 'Hair', 2: 'Neck', 3: 'Chest', 4: 'Groin', 5: 'Groin',
                                   15: 'Right Foot', 16: 'Left Foot'}[slot]
                    assert any(name.startswith(f'Tri {prefix_name} ') for name in names), model
                    assert dict(installed[b'BODY', part].fields)['MODL'] == f'Requiem\\{folder}\\{mesh}.nif\0'.encode()
        for item, mesh, ru, en in GRAZELANDS:
            clothing = installed[b'CLOT', item]
            fields = dict(clothing.fields)
            is_tunic = mesh == 'road_tunic'
            assert CLOTHING_DATA.unpack(fields['CTDT'])[0] == (2 if is_tunic else 0)
            if is_tunic:
                assert fields['ITEX'] == b'Requiem\\Grazelands\\road_tunic.dds\0'
                assert (ROOT / 'icons/Requiem/Grazelands/road_tunic.dds').is_file()
            parts = {3: item + '_f', 5: item + '_hem_f'} if is_tunic else {4: item + '_f'}
            assert female_parts(clothing) == parts
            assert fields['FNAM'].rstrip(b'\0').decode('cp1251') == (en if addon == 'Requiem_EN.omwaddon' else ru)
            for slot, body_id in parts.items():
                body = dict(installed[b'BODY', body_id].fields)
                assert body['BYDT'][0] == (3 if slot == 3 else 4)
                assert body['MODL'] == f'Requiem\\Grazelands\\{mesh}.nif\0'.encode('ascii')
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

    for mesh in ('gala_shoes', 'work_shoes', 'dress_shoes', 'sandals', 'reception_shoes', 'ceremony_shoes', 'daily_shoes'):
        check_footwear_outsoles(ROOT / f'meshes/Requiem/Hlaalu/{mesh}.nif')
    for mesh in ('court_slippers', 'gala_shoes', 't1_shoes', 't2_work_shoes', 't3_dress_shoes', 'n1_daily_shoes', 'n2_reception', 'n3_ceremony'):
        check_footwear_outsoles(ROOT / f'meshes/Requiem/TelvanniTown/{mesh}.nif')
    for mesh in ('gala_shoes', 'everyday_boots', 'dress_shoes', 'artisan_boots', 'n1_noble_shoes', 'n2_reception', 'n3_ceremony'):
        check_footwear_outsoles(ROOT / f'meshes/Requiem/RedoranTown/{mesh}.nif')
    check_seer_bodice(ROOT / 'meshes/Requiem/RitualRobes/mabrigash_seer.nif')
    mesh = ROOT / 'meshes/Requiem/Mabrigash/tunic.nif'
    shapes = _native_surface_blocks(mesh.read_bytes())['shapes']
    groups = {'Chest': set(), 'Groin': set()}
    for name in shapes:
        prefix, part, suffix = name.split(' ', 2)
        assert prefix == 'Tri' and suffix.startswith('1 Requiem Mabrigash ')
        groups[part].add(suffix.split()[-1])
    assert groups['Groin'] == {'left_panel', 'right_panel', 'apronL', 'apronR', 'wine_end', 'sash_end'}
    assert {'cloth', 'sash', 'strap', 'clasp'} <= groups['Chest']

    shared = {'linen', 'facing', 'sash', 'tail_brocade', 'mantle', 'woven_edge',
              'hood', 'hood_lining', 'hood_welt'}
    shirt_details = {
        ('Grazelands', 'road_tunic'): {'wrist_ties'},
        ('CoastRoad', 'tunic'): {'lap_binding', 'fastener_tabs', 'toggle', 'toggle_loops'},
    }
    for (area, shirt), details in shirt_details.items():
        mesh = ROOT / 'meshes/Requiem' / area / (shirt + '.nif')
        shapes = _native_surface_blocks(mesh.read_bytes())['shapes']
        assert set(shapes) == {
            f'Tri {part} 1 Requiem {area} {tag}'
            for part, tags in [('Chest', shared | details), ('Groin', {'wrap', 'border'})]
            for tag in tags
        }, mesh
        check_lowered_hood(mesh)
    grazelands = ROOT / 'meshes/Requiem/Grazelands/road_tunic.nif'
    check_sewn_mantle(grazelands)
    check_grazelands_sleeves(grazelands)
    coastal = ROOT / 'meshes/Requiem/CoastRoad/tunic.nif'
    # The short back panels should end within one trim width of each other.
    assert abs(rear_mantle_hem(coastal) - rear_mantle_hem(grazelands)) < 2.5

    ash = ROOT / 'meshes/Requiem/AshRoad'
    headwrap = _native_surface_blocks((ash / 'headwrap.nif').read_bytes())['shapes']
    assert set(headwrap) == {
        f'Tri Hair 1 Requiem AshRoad {tag}'
        for tag in ('crown', 'folded_edges', 'crossed_wrap', 'nape_panel', 'scarf', 'collar_fold')
    }
    coat = _native_surface_blocks((ash / 'coat.nif').read_bytes())['shapes']
    assert set(coat) == {
        f'Tri Chest 1 Requiem AshRoad {tag}'
        for tag in ('linen', 'facing', 'sash', 'storm_lapel', 'ties', 'tail_brocade', 'wrist_ties')
    } | {
        f'Tri Groin 1 Requiem AshRoad {tag}'
        for tag in ('wrap', 'border', 'hem_mend', 'rear_mend')
    }


if __name__ == '__main__':
    test_clothing_layers()
    print('PASS: installed clothing layers, replaceable panels and integrated road mantles.')
