"""Audit inventory and world art for every shipped item with a Requiem clothing BODY."""
from pathlib import Path

import numpy as np
from PIL import Image

from build_clothing_fitting_records import ADDONS, ROOT
from build_ingredient_harvest_patch import records
from build_requiem_cities_side_room import surfaces


def asset(value):
    return Path(value.rstrip(b'\0').decode('ascii').replace('\\', '/'))


def catalog(addon):
    rows = list(records(addon))
    bodies = {r.rid: asset(dict(r.fields)['MODL']) for r in rows if r.kind == b'BODY'}
    items = {}
    for r in rows:
        if r.kind != b'CLOT' and not (r.kind == b'ARMO' and r.rid == 'req_ash_road_headwrap'):
            continue
        worn = {bodies.get(v.rstrip(b'\0').decode('cp1251').lower()) for k, v in r.fields
                if k in ('BNAM', 'CNAM')}
        owned = {p for p in worn if p and p.parts[0].lower() == 'requiem'}
        if owned:
            fields = dict(r.fields)
            assert r.rid not in items
            items[r.rid] = (owned, asset(fields['MODL']), asset(fields['ITEX']))
    return items


def check_floor_layers(mesh, key):
    # Rasterize only triangles exactly on the support plane. Adjacent triangles
    # can share edges, but two panel interiors must never cover the same sample.
    occupied = set()
    for texture, vertices, faces in mesh:
        if not texture:
            continue
        flat = np.abs(vertices[faces, 2]).max(axis=1) < 1e-5
        for triangle in vertices[faces[flat], :2]:
            # Quarter-unit samples are sufficient to catch the affected hem bands.
            a, b, c = triangle * 4
            lo = np.floor(np.min(triangle*4, axis=0)).astype(int)
            hi = np.ceil(np.max(triangle*4, axis=0)).astype(int)
            x, y = np.mgrid[lo[0]:hi[0], lo[1]:hi[1]]
            px, py = x+.5-a[0], y+.5-a[1]
            ab, ac = b-a, c-a
            det = ab[0]*ac[1]-ab[1]*ac[0]
            if abs(det) < 1e-8:
                continue
            u = (px*ac[1]-py*ac[0])/det
            v = (ab[0]*py-ab[1]*px)/det
            inside = (u > 1e-6) & (v > 1e-6) & (u+v < 1-1e-6)
            samples = set(zip(x[inside], y[inside]))
            assert occupied.isdisjoint(samples), f'{key}: overlapping cloth layers on the support plane'
            occupied.update(samples)


def test_clothing_ground():
    items = catalog(ROOT / ADDONS[0])
    assert items and all(catalog(ROOT / name) == items for name in ADDONS[1:])
    assert len({g for _, g, _ in items.values()}) == len(items)
    assert len({i for _, _, i in items.values()}) == len(items)
    for key, (worn, ground, icon) in items.items():
        assert ground not in worn and ground.parts[0] == icon.parts[0] == 'Requiem', key
        path = ROOT / 'meshes' / ground
        assert b'NiSkinInstance' not in path.read_bytes(), key
        with Image.open(ROOT / 'icons' / icon) as im:
            assert im.format == 'DDS' and im.width == im.height >= 32, key
            assert im.convert('RGBA').getchannel('A').getextrema() == (0, 255), key
        # Fittings with a pickup hull ship a floor-aligned, folded or freestanding model.
        nif = path.read_bytes()
        if b'RootCollisionNode' not in nif:
            continue
        mesh = list(surfaces(path))
        if b'Pickup' in nif and b'NiStencilProperty' in nif:
            check_floor_layers(mesh, key)
        visible = np.concatenate([v[:, :3] for tex, v, f in mesh if tex])
        solid = np.concatenate([v[:, :3] for tex, v, f in mesh if tex is None])
        assert abs(visible[:, 2].min()) < .01, key
        np.testing.assert_allclose(solid.min(0), visible.min(0), atol=.01, err_msg=key)
        np.testing.assert_allclose(solid.max(0), visible.max(0), atol=.01, err_msg=key)
        for tex, v, f in mesh:
            assert np.isfinite(v).all() and f.min() >= 0 and f.max() < len(v), key
            if tex:
                diffuse = ROOT / tex.replace('\\', '/')
                assert diffuse.is_file() and diffuse.with_stem(diffuse.stem+'_n').is_file(), tex


if __name__ == '__main__':
    test_clothing_ground()
    print('PASS: localized clothing records, item-specific icons, static models, floor and pickup bounds.')
