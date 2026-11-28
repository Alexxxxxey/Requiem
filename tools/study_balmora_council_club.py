"""Stage/render the Council Club bar proposal; never register or replace game content.

Uses the existing native placement writer, asset resolver and table closure.
The disposable addon contains one NEW study cell and owned furniture statics.
Its calculated pictures are NOT OpenMW screenshots or gameplay acceptance.
"""
import argparse
from collections import deque
import hashlib
import json
import math
from pathlib import Path
import struct
import subprocess

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from audit_balmora_building_fit import Audit, rotation, terrain, vertical
from build_ore_placement import cstring, record, split_reference_fields
from build_property_catalog import config_files, records
from build_requiem_cities_eight_plates import ray
from build_requiem_cities_side_room import surfaces
from requiem_cities_mages_guild import placement_writer
from requiem_cities_tables import dining_table, counter_cap
from test_requiem_cities_placements import crossings, edges, hull

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / 'docs/assets/requiem_cities'
CELL = 'Requiem Study, Council Club Bar'
PLUGIN = 'Requiem_CouncilClub_Study.omwaddon'
TABLES = {'rqstudy_council_table04': 'furn_de_p_table_04',
          'rqstudy_council_table02': 'furn_de_p_table_02'}
CAP = 'rqstudy_council_counter_cap'
GENERATED = (*TABLES, CAP)
CELLAR_LEVEL = -2
CELLAR_FLOOR = 256*CELLAR_LEVEL
STORE_BOUNDS = (256, -256, 512, 0)


# Both the disposable scene and the shipped cell use the same plan.
from requiem_cities_council_layout import architecture, props as live_props
from requiem_cities_council_layout import TABLE04, TABLE02, CAP as LIVE_CAP


def props():
    aliases={TABLE04:'rqstudy_council_table04',TABLE02:'rqstudy_council_table02',LIVE_CAP:CAP}
    for group,(rid,*pose) in live_props():
        yield group,(aliases.get(rid,rid),*pose)


class Scene:
    def __init__(self, audit, stage):
        self.audit, self.stage = audit, stage
        self.models = {}
        self.solids = {}
        self.rows = []

    def source_path(self, rid):
        model = self.audit.objects[rid]['model']
        self.audit.assets.model(model)
        source = self.audit.assets.sources['meshes/' + model.replace('\\', '/').lower()]
        direct = Path(source['source'])
        if direct.is_file():
            return direct
        name = model.replace('\\', '/').split('/')[-1].lower()
        choices = [p for p in self.audit.assets.cache.rglob('*') if p.is_file() and p.name.lower() == name]
        return next(p for p in choices if hashlib.sha256(p.read_bytes()).hexdigest() == source['sha256'])

    def model(self, rid):
        if rid not in self.models:
            if rid in GENERATED:
                target = self.stage / 'meshes/rqstudy' / (rid + '.nif')
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(counter_cap() if rid == CAP else dining_table(self.source_path(TABLES[rid])))
                self.models[rid] = [(tex, v[:, :3], f) for tex, v, f in surfaces(target) if tex]
                source = target
            else:
                self.models[rid] = self.audit.assets.model(self.audit.objects[rid]['model'])
                source = self.source_path(rid)
            parts = list(surfaces(source, allow_untextured=True))
            collision = [(None, v[:, :3], f) for tex, v, f in parts if tex is None]
            self.solids[rid] = collision or self.models[rid]
        return self.models[rid]

    def add(self, group, p, ground=False):
        rid, x, y, z, yaw = p
        model = self.model(rid)
        if ground:
            z -= min(v[:, 2].min() for _, v, _ in model)
        pose = (x, y, z, 0, 0, math.radians(yaw))
        parts = [(tex, v @ rotation(pose).T + pose[:3], f) for tex, v, f in model]
        solids = [(tex, v @ rotation(pose).T + pose[:3], f) for tex, v, f in self.solids[rid]]
        self.rows.append({'group': group, 'placement': (rid, x, y, z, yaw), 'parts': parts, 'solids': solids})

    def triangles(self, groups, collision=False):
        field = 'solids' if collision else 'parts'
        return np.concatenate([v[f] for row in self.rows if row['group'] in groups for _, v, f in row[field]])


def bar_display(scene):
    """Mount two native shelves and ground six actual drinks on their boards."""
    walls = scene.triangles({'architecture-2'})
    shelf_base = 'furn_de_p_shelf_02'
    model = scene.model(shelf_base)
    back = max(v[:, 1].max() for _, v, _ in model)
    drinks = (('potion_comberry_wine_01', 'potion_local_liquor_01', 'potion_comberry_brandy_01'),
              ('potion_cyro_brandy_01', 'potion_comberry_wine_01', 'potion_local_liquor_01'))
    for tier, bottom in enumerate((88, 144)):
        # Bowed native plaster: attach to the closest point of the back face.
        contacts = []
        for x in (336, 384, 432):
            for height in (bottom, bottom+14, bottom+28):
                origin = np.array((x, 420, CELLAR_FLOOR+height), float)
                hits = ray(walls, origin, np.array((0., 1., 0.)))
                assert hits, ('Missing shelf wall', x, height)
                contacts.append(origin[1]+hits[0][0])
        y = min(contacts)-back+.1
        scene.add('lower', (shelf_base, 384, y, CELLAR_FLOOR+bottom, 0), ground=True)
        shelf = scene.rows[-1]
        shelf['wallGapRange'] = [round(min(contacts)-(y+back), 3), round(max(contacts)-(y+back), 3)]
        support = np.concatenate([v[f] for _, v, f in shelf['parts']])
        for dx, rid in zip((-36, 0, 36), drinks[tier]):
            xy = np.array(((384+dx, y-10),), float)
            top = vertical(support, xy, np.array((CELLAR_FLOOR+bottom-1.,)), highest=True)[0]
            assert np.isfinite(top), ('No bottle support', tier, dx)
            scene.add('display', (rid, *xy[0], float(top), 0), ground=True)
            scene.rows[-1]['supportShelf'] = shelf['placement']


def stage_addon(scene):
    paths, _ = config_files(Path(scene.audit.config['path']))
    master = next(p for p in paths if p.name.lower() == 'morrowind.esm')
    native_names = {dict(fields)['NAME'].rstrip(b'\0').decode('cp1251').lower()
                    for kind, fields, _ in records(master) if kind in ('STAT', 'ACTI', 'CONT', 'DOOR', 'MISC', 'ALCH')}
    missing = {row['placement'][0] for row in scene.rows} - native_names - set(GENERATED)
    assert not missing, ('Not defined in study/Morrowind', missing)
    definitions = [record('STAT', [('NAME', cstring(rid)),
                                 ('MODL', cstring('rqstudy\\' + rid + '.nif'))]) for rid in GENERATED]
    fields = [('NAME', cstring(CELL)), ('DATA', struct.pack('<Iii', 1, 0, 0)),
              ('AMBI', struct.pack('<4B4B4Bf', 109, 101, 87, 0, 92, 78, 61, 0, 45, 41, 38, 0, 1.0))]
    put = placement_writer(fields, {*scene.audit.objects, *GENERATED})
    for index, row in enumerate(scene.rows, 1):
        if row['group'] == 'exit':
            put(index, row['placement'], landing=(-21160.89648, -16810.26563, 617.18933, 0, 0, math.pi))
        else:
            put(index, row['placement'])
    definitions.append(record('CELL', fields))
    header = [('HEDR', struct.pack('<fI32s256sI', 1.3, 0, b'Requiem',
                                  b'Disposable Council Club study. NOT the live club.', len(definitions))),
              ('MAST', cstring(master.name)), ('DATA', struct.pack('<Q', master.stat().st_size))]
    path = scene.stage / PLUGIN
    path.write_bytes(record('TES3', header) + b''.join(definitions))
    # Roundtrip: a new cell only, no native overrides, scripts, quests or actors.
    parsed = list(records(path))
    assert [k for k, _, _ in parsed] == ['TES3', *(['STAT']*len(GENERATED)), 'CELL']
    prefix, refs = split_reference_fields(parsed[-1][1])
    assert dict(prefix)['NAME'].rstrip(b'\0').decode() == CELL
    assert len(refs) == len(scene.rows)
    assert len({dict(r)['FRMR'] for r in refs}) == len(refs)
    assert all(struct.unpack('<I', dict(r)['FRMR'])[0] >> 24 == 0 for r in refs)
    assert not any(k in ('DELE', 'SCRI', 'ANAM', 'CNAM') for r in refs for k, _ in r)
    return path


def burial_check(scene, shell_ref, world_origin_z):
    """The extra bay is underground, not merely outside the roof projection."""
    xy = np.array([(x, y) for x in range(272, 512, 8) for y in range(-240, 0, 8)], float)
    ceiling = vertical(scene.triangles({'architecture-2'}), xy,
                       np.full(len(xy), CELLAR_FLOOR+128.), highest=True)
    local = np.column_stack((xy-(384, 256), np.zeros(len(xy))))
    world = local @ rotation(shell_ref['position']).T + shell_ref['position'][:3]
    ground = terrain(scene.audit.lands, world[:, :2])
    cover = ground-(ceiling+world_origin_z)
    assert np.isfinite(cover).all(), 'Missing stock bay ceiling or LAND support'
    assert cover.min() >= 32, ('Stock roof above/too close to terrain', float(cover.min()))
    return {'samples': len(xy), 'minimumCover': round(float(cover.min()), 2),
            'coverAtPreviousCellarLevel': round(float(cover.min()-256), 2),
            'maximumCeilingWorldZ': round(float((ceiling+world_origin_z).max()), 2),
            'groundRange': [round(float(ground.min()), 2), round(float(ground.max()), 2)],
            'registration': 'provisional shellXY; floor0 anchored to native street threshold',
            'status': 'TESTED LAND clearance screen; neighbour foundations/native acceptance UNTESTED'}


def geometry_checks(scene):
    architecture_groups = {'architecture0', 'architecture-1', 'architecture-2', 'stair', 'stair_lower'}
    room = scene.triangles(architecture_groups, collision=True)
    # Both full native flights and their shared landing, from the cellar up.
    template = np.array([(128, y) for y in np.arange(224, 481, 4)] +
                        [(x, 480) for x in np.arange(132, 257, 4)], float)
    second = (template-(128, 384)) @ np.array(((0, 1), (-1, 0))) + (128, 128)
    joint = np.array([(x, 256) for x in range(36, 129, 4)], float)
    first = np.array([(128, y) for y in np.arange(260, 481, 4)] +
                     [(x, 480) for x in np.arange(132, 305, 4)], float)
    # Avoid exact shared-edge ownership after native float32 transforms.
    xy = np.concatenate((second, joint, first)) + .01
    normal = np.cross(room[:, 1] - room[:, 0], room[:, 2] - room[:, 0])
    up = room[normal[:, 2] > 1e-5]
    # Follow the top reachable support (36-unit point step screen). A ray from
    # below the flight would select the ramp UNDER its final landing ledge.
    # This point path does not simulate a whole actor stepping round that turn.
    floor, previous = [], float(CELLAR_FLOOR)
    for point in xy:
        origin = np.r_[point, previous+36]
        hits = ray(up, origin, np.array((0., 0., -1.)))
        z = origin[2]-hits[0][0] if hits else np.nan
        assert np.isfinite(z), ('Flight support missing', point.tolist(), 'previous', previous)
        floor.append(z); previous = z
    floor = np.array(floor)
    ceiling = vertical(room, xy, floor + 2)
    clearance = ceiling - floor
    assert np.isfinite(floor).all(), ('Flight support missing', xy[~np.isfinite(floor)].tolist())
    assert np.isfinite(ceiling).all(), ('Flight ceiling missing', xy[~np.isfinite(ceiling)].tolist())
    assert abs(floor[0]-CELLAR_FLOOR) < 1 and abs(floor[-1]) < 1, floor[[0, -1]]
    assert np.nanmin(clearance) >= 128, float(np.nanmin(clearance))
    assert np.max(np.abs(np.diff(floor))) <= 36, float(np.max(np.abs(np.diff(floor))))
    # Actual stair-ceiling surface, not the previous conservative flat box.
    stair = scene.triangles({'stair'})
    normal = np.cross(stair[:, 1] - stair[:, 0], stair[:, 2] - stair[:, 0])
    top = stair[(normal[:, 2] < -1e-5) & (stair[:, :, 2].min(1) > 80)]
    sample = np.array([(x, y) for x in range(16, 256, 8) for y in range(272, 512, 8)], float)
    ceil = vertical(top, sample, np.full(len(sample), 0.), True)
    shell = np.concatenate([v[f] for _, v, f in scene.audit.assets.model(scene.audit.objects['ex_hlaalu_b_04']['model'])])
    roof = vertical(shell, sample - (384, 256), np.full(len(sample), -1000.), True)
    valid = np.isfinite(ceil) & np.isfinite(roof)
    over = ceil[valid] - 51 - roof[valid]
    # The new flight is under the old low A1 volume; do not introduce another
    # roof protrusion while solving the burial of the external stock bay.
    lower_stair = scene.triangles({'stair_lower'})
    lower_xy = np.array([(x, y) for x in range(16, 256, 8) for y in range(16, 256, 8)], float)
    lower_ceil = vertical(lower_stair, lower_xy, np.full(len(lower_xy), -513.), highest=True)
    lower_roof = vertical(shell, lower_xy-(384, 256), np.full(len(lower_xy), -1000.), highest=True)
    lower_valid = np.isfinite(lower_ceil) & np.isfinite(lower_roof)
    assert lower_valid.all(), ('Lower stair roof coverage missing', int((~lower_valid).sum()))
    lower_cover = lower_roof[lower_valid]-(lower_ceil[lower_valid]-51)
    assert lower_cover.min() > 0, ('New stair protrudes through roof', float(lower_cover.min()))
    # Exactly the six core bays and one annex, rather than a complete3x3 floor.
    tiles = {'in_hlaalu_room_corner', 'in_hlaalu_room_side', 'in_hlaalu_room_center'}
    bays = {(math.floor(row['placement'][1]/256), math.floor(row['placement'][2]/256))
            for row in scene.rows if row['group'] == 'architecture-2' and row['placement'][0] in tiles}
    bays.add((0, 0))  # the reserved whole lower-flight bay
    assert bays == {(x, y) for x in range(3) for y in range(2)} | {(1, -1)}, bays
    # Entry leaf planes/thresholds; no claim that a 49-unit reveal is resolved.
    street_ref = next(r for refs in scene.audit.groups.values() for r in refs
                      if r['refId'] == 'morrowind.esm:00a0d6')
    street = scene.audit.tris(street_ref)
    threshold = float(street[:, :, 2].min())
    shell_ref = next(r for refs in scene.audit.groups.values() for r in refs
                     if r['refId'] == 'morrowind.esm:008536')
    local_door = (np.array(street_ref['position'][:3])-shell_ref['position'][:3]) @ rotation(shell_ref['position'])
    # Reuse the existing Cities finite edge/triangle penetration check. Floors
    # and intended tabletop/foot contacts are excluded; walls include stock posts.
    visual = scene.triangles(architecture_groups)
    normals = np.cross(visual[:, 1]-visual[:, 0], visual[:, 2]-visual[:, 0])
    walls = visual[abs(normals[:, 2]) < np.linalg.norm(normals, axis=1)*.85]
    furnishings = [(row, np.concatenate([v[f] for _, v, f in row['parts']]))
                   for row in scene.rows if row['group'] in ('upper', 'lower', 'display')]
    failures = []
    for i, (row, tris) in enumerate(furnishings):
        lo, hi = tris.min((0, 1)), tris.max((0, 1))
        near = walls[(walls.max(1) >= lo+.5).all(1) & (walls.min(1) <= hi-.5).all(1)]
        if len(crossings(edges(tris), near)):
            failures.append(('wall', row['placement']))
        for other, t in furnishings[i+1:]:
            a, b = t.min((0, 1)), t.max((0, 1))
            if (hi < a+.5).any() or (b < lo+.5).any(): continue
            hits = np.concatenate((crossings(edges(tris), t).reshape(-1, 3), crossings(edges(t), tris).reshape(-1, 3)))
            # Coplanar shelf/bottle-bottom contact is the intended support,
            # including native float32 triangulation edges through that base.
            supported = (other.get('supportShelf') == row['placement'] or row.get('supportShelf') == other['placement'])
            if supported and len(hits):
                bottle = t if other['group'] == 'display' else tris
                hits = hits[abs(hits[:, 2]-bottle[:, :, 2].min()) > .05]
            if len(hits):
                failures.append(('furniture', row['placement'], other['placement']))
    assert not failures, failures
    supports = scene.triangles({'lower'})
    for row in scene.rows:
        if row['group'] != 'display': continue
        points = np.concatenate([v for _, v, _ in row['parts']])
        x, y = row['placement'][1:3]; bottom = points[:, 2].min()
        hits = ray(supports, np.array((x, y, bottom+1.)), np.array((0., 0., -1.)))
        assert hits and abs(bottom-(bottom+1-hits[0][0])) < .3, ('Bottle not supported', row['placement'])
        overhead = vertical(visual, np.array(((x, y),)), np.array((points[:, 2].max(),)))[0]
        assert np.isfinite(overhead) and overhead-points[:, 2].max() > 1, ('Bottle/ceiling', row['placement'])
    door = next(row for row in scene.rows if row['group'] == 'door')
    rid, x, y, z, yaw = door['placement']
    for angle in range(91):
        pose = (x, y, z, 0, 0, math.radians(yaw+angle))
        leaf = np.concatenate([(v @ rotation(pose).T+pose[:3])[f] for _, v, f in scene.model(rid)])
        for row, other in furnishings:
            a, b = other.min((0, 1)), other.max((0, 1))
            if (leaf.max((0, 1)) < a+.5).any() or (b < leaf.min((0, 1))+.5).any(): continue
            assert not len(crossings(edges(leaf), other)), ('Door/furniture', angle, row['placement'])
    return {'furnishingPenetrations': {'objects': len(furnishings), 'failures': failures},
            'doorFurniturePoses': 91,
            'planRoutes': {str(level): routes(scene, level) for level in (0, CELLAR_LEVEL)},
            'stairCentreline': {'samples': len(xy), 'supported': True,
                'minimumHeadroom': round(float(np.nanmin(clearance)), 2),
                'maximumSampleRise': round(float(np.max(np.abs(np.diff(floor)))), 2),
                'actorEnvelope': 'point support/128 headroom only;56 diameter turn, stepping and native travel UNTESTED',
                'path': np.column_stack((xy, floor)).round(3).tolist()},
            'stairRoof': {'samples': len(sample), 'ceilingSamples': int(np.isfinite(ceil).sum()),
                'missingExteriorCoverage': int((np.isfinite(ceil) & ~np.isfinite(roof)).sum()),
                'maximumActualCeilingOverrun': round(float(over.max()), 2),
                'overrunSamples': int((over > .1).sum()),
                'registration': 'provisional shell-local floor=-51; XY=(planX-384,planY-256)',
                'status': 'REVIEW; not an accepted facade fit'},
            'streetThresholdWorldZ': round(threshold, 3),
            'cellarFootprint': {'coreModules': [3, 2], 'extraStoreModules': 1,
                'totalModules': 7, 'floor': CELLAR_FLOOR, 'nativeStairFlights': 2,
                'storeBounds': STORE_BOUNDS, 'bays': sorted(bays)},
            'lowerStairRoof': {'samples': len(lower_xy), 'minimumCover': round(float(lower_cover.min()), 2),
                'ceilingSamples': int(np.isfinite(lower_ceil).sum()),
                'missingExteriorCoverage': int((np.isfinite(lower_ceil) & ~np.isfinite(lower_roof)).sum()),
                'registration': 'same provisional shell registration as upper flight',
                'status': 'TESTED sampled cover; native seams/actor-radius route UNTESTED'},
            'storeBurial': burial_check(scene, shell_ref, threshold),
            'streetRevealScreen': {'depthFromPlanFront': round(float(local_door[1]+256), 3),
                'status': 'UNTESTED connector; study frame at planY=0 is not an aligned street junction'}}


def clip(tri, z, above=False):
    out = []
    for a, b in zip(tri, np.roll(tri, -1, axis=0)):
        ka, kb = (a[2] >= z, b[2] >= z) if above else (a[2] <= z, b[2] <= z)
        if ka: out.append(a)
        if ka != kb: out.append(a + (b-a) * (z-a[2]) / (b[2]-a[2]))
    return [np.array((out[0], out[i], out[i+1])) for i in range(1, len(out)-1)]


def routes(scene, level):
    """56-unit horizontal circle against native wall/post and furniture footprints.

    The complete stair bay is reserved. This proves planar circulation only,
    not the L-turn, sitting animations or simultaneous actor traffic.
    """
    ymin = 0 if level == 0 else -256
    xx, yy = np.meshgrid(np.arange(0, 769, 4), np.arange(ymin, 513, 4))
    ok = (xx >= 28) & (xx <= 740) & (yy >= ymin+28) & (yy <= 484)
    if level != 0: ok &= (yy >= 0) | ((xx >= 256) & (xx <= 512))

    def block(poly):
        if len(poly) < 2: return
        lo = np.floor((poly.min(0)-(0, ymin)-28)/4).astype(int)
        hi = np.ceil((poly.max(0)-(0, ymin)+28)/4).astype(int)
        x0, y0 = np.maximum(lo, 0); x1, y1 = np.minimum(hi, (192, ok.shape[0]-1))
        if x1 < x0 or y1 < y0: return
        px, py = xx[y0:y1+1, x0:x1+1], yy[y0:y1+1, x0:x1+1]
        dist = np.full(px.shape, np.inf); inside = np.ones(px.shape, bool)
        area = 0.
        for a, b in zip(poly, np.roll(poly, -1, axis=0)):
            e = b-a; den = float(e @ e)
            if den < 1e-10: continue
            t = np.clip(((px-a[0])*e[0]+(py-a[1])*e[1])/den, 0, 1)
            dist = np.minimum(dist, np.hypot(px-a[0]-t*e[0], py-a[1]-t*e[1]))
            inside &= e[0]*(py-a[1])-e[1]*(px-a[0]) >= -1e-6
            area += a[0]*b[1]-a[1]*b[0]
        if abs(area) < 1e-5: inside[:] = False
        ok[y0:y1+1, x0:x1+1] &= ~((dist < 28-.01) | inside)

    if level == 0:
        block(np.array(((0, 256), (256, 256), (256, 512), (0, 512))))
    block(np.array(((0, 0), (256, 0), (256, 256), (0, 256))))
    room = scene.triangles({f'architecture{level}'})
    normals = np.cross(room[:, 1]-room[:, 0], room[:, 2]-room[:, 0])
    for tri in room[abs(normals[:, 2]) < np.linalg.norm(normals, axis=1)*.85]:
        for lower in clip(tri, level*256+1, above=True):
            for upper in clip(lower, level*256+128): block(hull(upper[:, :2]))
    for row in scene.rows:
        if row['group'] == ('upper' if level == 0 else 'lower'):
            block(hull(np.concatenate([v for _, v, _ in row['parts']])[:, :2]))
    if level == CELLAR_LEVEL:
        door = next(row for row in scene.rows if row['group'] == 'door')
        rid, x, y, z, yaw = door['placement']; pose = (x, y, z, 0, 0, math.radians(yaw+90))
        block(hull(np.concatenate([v @ rotation(pose).T+pose[:3] for _, v, _ in scene.model(rid)])[:, :2]))
    seed = (640, 64) if level == 0 else (320, 128)
    goals = ({'central aisle': (384, 300), 'entry hall': (600, 80), 'Sovor': (578, 96),
              'Sovor visitor': (388, 196), 'chair1': (585, 224), 'chair2': (695, 224),
              'chair3': (585, 376), 'chair4': (695, 376), 'stair landing': (320, 432),
              'rear aisle': (532, 400)} if level == 0 else
             {'bar approach': (384, 272), 'Banor': (384, 416),
              'staff left entrance': (256, 416), 'staff right entrance': (512, 416),
              'meeting1': (585, 144), 'meeting2': (695, 144),
              'meeting3': (585, 296), 'meeting4': (695, 296),
              'meeting hall': (384, 240), 'rear aisle': (128, 384),
              'store approach': (384, 64), 'stock access': (384, -32)})
    def ix(p): return round((p[1]-ymin)/4), round(p[0]/4)
    start = ix(seed); assert ok[start], ('Blocked seed', level, seed)
    seen, q = {start}, deque([start])
    while q:
        i, j = q.popleft()
        for a, b in ((i-1, j), (i+1, j), (i, j-1), (i, j+1)):
            if 0 <= a < ok.shape[0] and 0 <= b < ok.shape[1] and ok[a, b] and (a, b) not in seen:
                seen.add((a, b)); q.append((a, b))
    result = {name: ix(p) in seen for name, p in goals.items()}
    assert all(result.values()), ('Unreachable native-footprint targets', level, result)
    return {'actorDiameter': 56, 'raster': 4, 'goals': result, 'stairs': 'reserved; not a3D walking proof'}


def raster(triangles, colors, size=(1640, 840)):
    # Orthographic software depth renderer. Native triangles, no invented rooms.
    eye = np.array((1., -1.55, 1.85)); eye /= np.linalg.norm(eye)
    right = np.cross((0, 0, 1), eye); right /= np.linalg.norm(right)
    up = np.cross(eye, right); basis = np.array((right, up, eye))
    q = triangles @ basis.T
    lo, hi = q[:, :, :2].min((0, 1)), q[:, :, :2].max((0, 1))
    w, h = size; scale = min((w-70)/(hi[0]-lo[0]), (h-50)/(hi[1]-lo[1]))
    xy = (q[:, :, :2] - (lo+hi)/2) * scale
    xy[:, :, 0] += w/2; xy[:, :, 1] = h/2-xy[:, :, 1]
    result = np.full((h, w, 3), (239, 235, 225), np.uint8)
    depth = np.full((h, w), -np.inf)
    light = np.array((-.35, -.5, 1.)); light /= np.linalg.norm(light)
    for tri, p, z, color in zip(triangles, xy, q[:, :, 2], colors):
        n = np.cross(tri[1]-tri[0], tri[2]-tri[0]); length = np.linalg.norm(n)
        if length < 1e-6: continue
        shade = .62 + .38*abs(float(n @ light)/length)
        x0, y0 = np.maximum(np.floor(p.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(p.max(0)).astype(int), (w-1, h-1))
        if x1 < x0 or y1 < y0: continue
        u, v = p[1]-p[0], p[2]-p[0]; det = u[0]*v[1]-u[1]*v[0]
        if abs(det) < 1e-6: continue
        yy, xx = np.mgrid[y0:y1+1, x0:x1+1]; xx = xx+.5-p[0, 0]; yy = yy+.5-p[0, 1]
        a = (xx*v[1]-yy*v[0])/det; b = (u[0]*yy-u[1]*xx)/det
        zz = z[0]+a*(z[1]-z[0])+b*(z[2]-z[0]); patch = depth[y0:y1+1, x0:x1+1]
        mask = (a>=0)&(b>=0)&(a+b<=1)&(zz>patch)
        patch[mask] = zz[mask]; result[y0:y1+1, x0:x1+1][mask] = np.array(color)*shade
    return Image.fromarray(result)


def picture(scene, level):
    triangles, colors = [], []
    groups = {'stair', f'architecture{level}', 'upper' if level == 0 else 'lower'}
    if level == CELLAR_LEVEL: groups.add('display')
    if level == CELLAR_LEVEL: groups |= {'door', 'stair_lower'}
    for row in scene.rows:
        if row['group'] not in groups: continue
        rid = row['placement'][0]
        for tex, v, f in row['parts']:
            t = (tex or '').lower()
            color = (156, 124, 81) if 'wood' in t else (173, 157, 127)
            if row['group'] in ('upper', 'lower', 'door'):
                color = (156, 103, 58) if 'chair' in rid else (130, 89, 52)
            for tri in v[f]:
                # Keep the back wall/shelves high enough to read the bar display.
                height = 210 if level == CELLAR_LEVEL and (row['group']=='display' or
                    'shelf' in rid or (row['group'].startswith('architecture') and tri[:, 1].min()>470)) else 105
                for cut in clip(tri, height+level*256):
                    triangles.append(cut); colors.append(color)
    render = raster(np.array(triangles), colors)
    out = Image.new('RGB', (1740, 1100), '#efebe1'); out.paste(render, (50, 134))
    d = ImageDraw.Draw(out); ff = '/System/Library/Fonts/Supplemental/Arial.ttf'
    fonts = {n: ImageFont.truetype(ff, n) for n in (22, 28, 38)}
    title = 'Клуб Совета · зал бара' if level == 0 else 'Клуб Совета · погреб 2×3 и кладовая 1×1'
    d.text((48, 28), title, fill='#2b342f', font=fonts[38])
    d.text((48, 83), 'Расчётный разрез из игровых моделей · крыша и часть стен сняты · не скриншот игры', fill='#68604f', font=fonts[22])
    text = ('Общий стол на четверых; отдельное место Совора; свободный входной зал.',
            'Слева — полный штатный лестничный блок. Низкий объём под наружной лестницей закрыт.') if level == 0 else (
            'В глубине стойка Банора и две полки с выпивкой; справа стол на четверых.',
            'Перед основным объёмом — кладовая; два полных лестничных марша внутри корпуса.')
    for i, line in enumerate(text): d.text((48, 980+i*41), line, fill='#4d5145', font=fonts[22])
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--config', type=Path, default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--stage', type=Path, default=Path('/private/tmp/requiem-council-study-20261115'))
    p.add_argument('--native-check', action='store_true', help='Parse the staged addon/NIFs with OpenMW tools (not gameplay).')
    args = p.parse_args(); args.stage.mkdir(parents=True, exist_ok=True)
    audit = Audit(args.config, Path('/private/tmp/requiem-council-plan-20261115'))
    original_config = hashlib.sha256(args.config.read_bytes()).hexdigest()
    content_before = audit.content
    scene = Scene(audit, args.stage)
    for group, item in architecture(): scene.add(group, item)
    for group, item in props(): scene.add(group, item, ground=True)
    bar_display(scene)
    result = geometry_checks(scene)
    path = stage_addon(scene)
    result['nativeParser'] = 'UNTESTED in this build'
    if args.native_check:
        subprocess.run(['/Applications/OpenMW.app/Contents/MacOS/niftest',
                        *(str(args.stage/'meshes/rqstudy'/f'{rid}.nif') for rid in GENERATED)], check=True)
        subprocess.run(['/Applications/OpenMW.app/Contents/MacOS/esmtool', '-q', '-C', 'dump', str(path)], check=True)
        result['nativeParser'] = 'TESTED niftest3 resources; esmtool CELL/reference parsing. Gameplay UNTESTED.'
    result.update(status='PROTOTYPE / NOT INSTALLED', cell=CELL, addon=str(path),
                  placements=[{k: v for k, v in row.items() if k not in ('parts', 'solids')} for row in scene.rows],
                  nativeGameplay='UNTESTED', config=audit.config, content=content_before, assets=audit.assets.sources,
                  studyResources=[{'file': str(p.relative_to(args.stage)), 'sha256': hashlib.sha256(p.read_bytes()).hexdigest()}
                                  for p in (path, *(args.stage/'meshes/rqstudy'/f'{rid}.nif' for rid in GENERATED))],
                  productionEdits=False, actorsOrQuestCopies=False)
    ART.mkdir(parents=True, exist_ok=True)
    for level, name in ((0, 'hall'), (CELLAR_LEVEL, 'cellar')):
        picture(scene, level).save(ART/f'balmora_council_club_study_{name}.png')
    (ART/'balmora_council_club_study.json').write_text(json.dumps(result, ensure_ascii=False, indent=2))
    assert original_config == hashlib.sha256(args.config.read_bytes()).hexdigest()
    current = config_files(args.config)[0]
    assert content_before == [{'file': x.name, 'sha256': hashlib.sha256(x.read_bytes()).hexdigest()} for x in current]
    print(json.dumps({k: ({a: b for a, b in v.items() if a != 'path'} if isinstance(v, dict) else v)
                      for k, v in result.items() if k in ('status', 'stairCentreline', 'stairRoof',
                          'streetThresholdWorldZ', 'planRoutes', 'furnishingPenetrations', 'doorFurniturePoses',
                          'cellarFootprint', 'storeBurial')}, ensure_ascii=False))


if __name__ == '__main__': main()
