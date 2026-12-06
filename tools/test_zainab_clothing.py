"""Check the worn Zainab shirts, their shared linen and the visible neck opening."""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from build_clothing_fitting_records import ADDONS, CLOTHING_DATA, ROOT, ZAINAB
from build_ingredient_harvest_patch import records
from build_requiem_cities_side_room import surfaces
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


def test_linen_binding_weave():
    mesh = ROOT / 'meshes/Requiem/Zainab/blouse.nif'
    texture = ROOT / 'textures/Requiem/Zainab/linen_edge.dds'
    with Image.open(texture) as image:
        pixels = np.array(image.size)

    checked = 0
    for name, vertices, faces in surfaces(mesh):
        if ROOT / name.replace('\\', '/') != texture:
            continue
        triangles = vertices[faces]
        edges = triangles[:, 1:, :3] - triangles[:, :1, :3]
        area = np.linalg.norm(np.cross(edges[:, 0], edges[:, 1]), axis=1)
        valid = area > 1e-8
        texels = (triangles[:, 1:, 6:8] - triangles[:, :1, 6:8]) * pixels
        # The two singular values are texels per world unit along the principal axes.
        scale = np.linalg.svd(np.linalg.pinv(edges[valid]) @ texels[valid], compute_uv=False)
        stretched = scale[:, 0] > 4 * scale[:, 1]
        assert area[valid][stretched].sum() < .01 * area[valid].sum(), name
        checked += 1
    assert checked >= 1, 'No linen binding in the standalone Zainab shirt'


def test_linen_front_uv_continuity():
    mesh = ROOT / 'meshes/Requiem/Zainab/blouse.nif'
    linen, = (vertices for name, vertices, _ in surfaces(mesh)
              if Path(name.replace('\\', '/')).name == 'linen.dds')
    # The shirt front and its extension to the collar are one piece of linen.
    # UV splits at the sleeves or on the separate collar binding are intentional.
    front = linen[(abs(linen[:, 0]) < 7) & (linen[:, 1] > 3) & (linen[:, 2] > 108)]
    assert len(front) > 0
    positions = np.unique(front[:, :3], axis=0)
    samples = np.unique(front[:, [0, 1, 2, 6, 7]], axis=0)
    assert len(samples) == len(positions), 'The linen weave breaks below the collar'


def test_wrap_neckline_cut():
    mesh = ROOT / 'meshes/Requiem/Zainab/layered.nif'
    trim = np.vstack([vertices for name, vertices, _ in surfaces(mesh)
                      if Path(name.replace('\\', '/')).name == 'vest_binding.dds'])
    x, y, z = trim[:, :3].T
    # Follow the inner gold edge from the upper chest to the shoulder turn.
    front = (y > 2.9) & (z > 112) & (abs(x) < 8) & (abs(trim[:, 6] - .0275) < .004)
    slopes = []
    for side in (-1, 1):
        points = np.unique(trim[front & (side * x > 0), :3], axis=0)
        assert len(points) >= 3 and np.ptp(points[:, 2]) > 3
        slope, intercept = np.polyfit(points[:, 2], points[:, 0], 1)
        deviation = points[:, 0] - (slope * points[:, 2] + intercept)
        assert abs(deviation).max() < .08, 'Wavy edge on the red wrap neckline'
        slopes.append(side * slope)
    assert min(slopes) > 0 and abs(slopes[0] - slopes[1]) < .05


def test_neckline_coverage():
    # Equipping the shirt removes Robert's Chest. Only the Neck can cover the
    # opening between the head and the linen in a view from above.
    reference = ROOT / 'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'
    neck = next(m for m in json.loads(reference.read_text())['meshes'] if m['name'] == 'Tri Neck')
    mask = Image.new('1', (320, 320))
    draw = ImageDraw.Draw(mask)
    centre = np.array([0, 1.3])
    scale = 20  # pixels per model unit

    def cover(vertices, faces):
        pixels = np.rint((vertices[:, :2] - centre) * scale + 160).astype(int)
        for face in faces:
            draw.polygon([tuple(pixels[index]) for index in face], fill=1)

    cover(np.asarray(neck['vertices']), neck['faces'])
    for _, vertices, faces in surfaces(ROOT / 'meshes/Requiem/Zainab/blouse.nif'):
        # Exclude fabric lower on the chest that would hide the hole in projection.
        upper = (vertices[faces, 2].min(axis=1) > 109) & (abs(vertices[faces, 0]).max(axis=1) < 11)
        cover(vertices, faces[upper])

    y, x = np.indices(mask.size)
    radius = np.hypot(x - 160, y - 160) / scale
    # Sample the collar around the neck, outside the opening for the head.
    assert np.asarray(mask)[(radius >= 4) & (radius <= 6.5)].all(), 'Gap between the shirt and Robert neck'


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
    test_linen_binding_weave()
    test_linen_front_uv_continuity()
    test_wrap_neckline_cut()
    test_neckline_coverage()
    print('PASS: neck coverage, straight wrap neckline, linen weave, shared shirt geometry, skin and materials, and three localized items.')
